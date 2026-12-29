## Practice controls and cameras. The original measurement scene stays independent.
extends "res://stadium.gd"
const Drill = preload("res://simulation/practice.gd")
const Swing = preload("res://simulation/swing.gd")
const PracticeLineup = preload("res://actors/practice_lineup.gd")
const Audio = preload("res://actors/contact_audio.gd")
var fx := Audio.new()
var session: Drill
var pad := false
var stick := Vector2.ZERO
var trigger := false
var tracking := false
var show_stats := false
var testing := false
var frozen := false
var visual_time := 0.0
var reported := -1

func _ready() -> void:
	add_child(fx)
	session = Drill.new(lineup.release_point,Players.RELEASE)
	ui.game = self
	set_view(0)
	var args := OS.get_cmdline_user_args()
	if "--qa" in args or "--p0" in args:
		get_tree().change_scene_to_file.call_deferred("res://stadium.tscn")
		return
	if "--p2-qa" in args:
		testing = true
		var review_probe: Node = load("res://tests/p2_viewer.gd").new()
		add_child(review_probe)
		review_probe.call_deferred("run",self)
	if "--p1-qa" in args:
		testing = true
		var probe: Node = load("res://tests/p1_runtime.gd").new()
		add_child(probe)
		probe.call_deferred("run",self)
	Input.joy_connection_changed.connect(_pad_changed)

func _pad_changed(_id: int, connected: bool) -> void:
	if not connected and pad:
		stick = Vector2.ZERO
		trigger = false
		pad = false
		_suspend()

func _suspend() -> void:
	if not session or session.paused:
		return
	session.paused = true
	stick = Vector2.ZERO

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not testing and session and not session.ready():
		_suspend()

func _physics_process(dt: float) -> void:
	if not session or frozen or session.paused:
		return
	if pad and stick.length()>.14:
		var amount := minf(1,(stick.length()-.14)/.86)
		var dir := stick.normalized()*amount
		var dx := dir.x * (.5 if session.batting else -.5)
		session.move_cursor(session.aim + Vector3(dx,-dir.y*.70,0)*(dt/.16))
	session.advance(dt)
	fx.sync(session)
	if session.batting and session.state==Drill.REVIEW and session.group.size()==Drill.GROUP and reported!=session.sequence:
		reported = session.sequence
		show_stats = true
		_suspend()

func _process(_dt: float) -> void:
	if not session or frozen:
		return
	var age := session.t
	if session.state == Drill.PLAY and not session.paused:
		age += Engine.get_physics_interpolation_fraction()*session.rate()*BallPath.DT
		if not session.resolved:
			age = minf(age,session.pitch.contact_time)
	render_age(age)

func render_age(age: float) -> void:
	visual_time = age
	var rigs := lineup as PracticeLineup
	rigs.present(session,age)
	# The foreground catcher is culled in the batter camera. Hide his caught ball too.
	lineup.ball.visible = not (session.batting and not session.path and age>=session.pitch.glove_time)
	var since := age-session.pitch.contact_time
	if session.path and since>=.12:
		tracking = true
		_follow(since)
	elif tracking or view != (0 if session.batting else 1):
		tracking = false
		set_view(0 if session.batting else 1)
	ui.queue_redraw()

func _follow(since: float) -> void:
	# Keep home and the ball in the first shot, then travel toward the landing point.
	var ball := lineup.ball.position
	var along := Vector3(ball.x,0,ball.z)
	var far := smoothstep(8,54,along.length())
	var focus_point := along*lerpf(.69,.95,far)
	focus_point.y = ball.y*.64
	camera.position = focus_point + Vector3(-5.8,22.0+4*far+ball.y*.28,23.0+17*far)
	camera.look_at(focus_point)
	camera.fov = 43.0
	camera.cull_mask = 3
	# Fully observed trajectory is available at the end of the follow shot.
	if since > session.path.flight_time and session.path.flight_time>.9:
		camera.fov += 2*smoothstep(0,.50,since-session.path.flight_time)

func target_at(point: Vector2) -> Vector3:
	var plane := Plane(Vector3.BACK,Field.FRONT)
	var hit = plane.intersects_ray(camera.project_ray_origin(point),camera.project_ray_normal(point))
	return hit if hit != null else session.aim

func _point(point: Vector2) -> void:
	if session.paused or ui.action_at(point)!="" or tracking:
		return
	if not session.batting and ui.on_inset(point):
		session.move_cursor(ui.inset_target(point))
	else:
		session.move_cursor(target_at(point))

func open_review() -> void:
	if frozen or session.paused or not session.ready():
		return
	frozen = true
	stick = Vector2.ZERO
	var panel = load("res://review.tscn").instantiate()
	panel.host = self
	add_child(panel)

func _unhandled_input(ev: InputEvent) -> void:
	if not session or frozen and not testing:
		return
	var command := ""
	if ev is InputEventMouseMotion:
		pad = false
		_point(ev.position)
	elif ev is InputEventMouseButton and ev.pressed:
		pad = false
		if ev.button_index==MOUSE_BUTTON_LEFT:
			command = ui.action_at(ev.position)
			if command == "":
				_point(ev.position)
				command = "press"
		elif ev.button_index==MOUSE_BUTTON_RIGHT:
			_point(ev.position)
			command = "power" if session.batting else "cancel"
		elif ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			command = "prev" if ev.button_index==MOUSE_BUTTON_WHEEL_UP else "next"
	elif ev is InputEventKey and not ev.echo:
		pad = false
		if ev.pressed:
			command = {KEY_1:"s0",KEY_2:"s1",KEY_3:"s2",KEY_TAB:"change",KEY_F2:"review",KEY_F3:"live",KEY_F4:"title",
				KEY_ENTER:"enter",KEY_KP_ENTER:"enter",KEY_R:"retry",KEY_SPACE:"focus",
				KEY_SHIFT:"bunt",KEY_ESCAPE:"pause",KEY_P:"pause",KEY_V:"pace",KEY_F:"predict",
				KEY_G:"rhythm",KEY_Q:"stats",KEY_M:"mute",KEY_LEFT:"prev",KEY_RIGHT:"next"}.get(ev.keycode,"")
		else:
			command = {KEY_SHIFT:"unbunt",KEY_SPACE:"unfocus"}.get(ev.keycode,"")
	elif ev is InputEventJoypadMotion:
		if ev.axis == JOY_AXIS_LEFT_X or ev.axis == JOY_AXIS_LEFT_Y:
			stick[ev.axis] = ev.axis_value
			if stick.length()>.14:
				pad = true
		if ev.axis == JOY_AXIS_TRIGGER_LEFT and trigger != (ev.axis_value>.45):
			trigger = not trigger
			pad = true
			command = "focus" if trigger else "unfocus"
	elif ev is InputEventJoypadButton:
		pad = true
		if ev.pressed:
			command = {JOY_BUTTON_A:"primary",JOY_BUTTON_X:"power",JOY_BUTTON_B:"cancel",
				JOY_BUTTON_RIGHT_SHOULDER:"change",JOY_BUTTON_LEFT_SHOULDER:"bunt",
				JOY_BUTTON_Y:"retry",JOY_BUTTON_DPAD_LEFT:"s0",JOY_BUTTON_DPAD_UP:"s1",
				JOY_BUTTON_DPAD_RIGHT:"s2",JOY_BUTTON_DPAD_DOWN:"pace",JOY_BUTTON_START:"pause",
				JOY_BUTTON_BACK:"stats",JOY_BUTTON_LEFT_STICK:"predict",JOY_BUTTON_RIGHT_STICK:"rhythm"}.get(ev.button_index,"")
		elif ev.button_index==JOY_BUTTON_LEFT_SHOULDER:
			command = "unbunt"
	if command!="":
		act(command)
		get_viewport().set_input_as_handled()

func act(command: String) -> void:
	input_us = Time.get_ticks_usec()
	last_input = command
	var d := session
	var before := d.state
	if command=="mute":
		fx.muted = not fx.muted
		d.set_notice("音效已关闭" if fx.muted else "音效已开启")
		return
	if command=="unbunt":
		d.release_bunt()
		return
	if command=="unfocus":
		d.concentrate(false)
		return
	if d.paused:
		if command in ["pause","cancel","enter","primary","resume","stats"]:
			d.paused = false
			show_stats = false
		return
	if command in ["pause","stats"]:
		show_stats = command=="stats"
		_suspend()
		return
	if d.resolved and command=="retry":
		d.state = Drill.REVIEW
	if d.ready():
		match command:
			"title": get_tree().change_scene_to_file.call_deferred("res://game.tscn")
			"review": open_review()
			"live": get_tree().change_scene_to_file.call_deferred("res://live.tscn")
			"change","batter","pitcher":
				var as_batter := not d.batting if command=="change" else command=="batter"
				d.prepare(as_batter)
			"s0","s1","s2": d.select(int(command.right(1)))
			"prev": d.select(d.kind-1)
			"next": d.select(d.kind+1)
			"pace": d.pace = (d.pace+1)%Drill.SPEEDS.size()
			"predict": d.predict = not d.predict
			"rhythm": d.rhythm = not d.rhythm
			"retry": d.start(true)
			"primary","enter": d.start()
			"cancel": d.cancel()
			"press","power":
				if d.batting and d.state==Drill.READY:
					d.set_notice("等出手  ·  按 Enter 开球")
				elif not d.batting:
					d.press()
		if tracking or view != (0 if d.batting else 1):
			tracking = false
			set_view(0 if d.batting else 1)
	else:
		match command:
			"press","primary": d.press()
			"power": d.attempt(Swing.POWER)
			"bunt": d.attempt(Swing.BUNT)
			"focus": d.concentrate(true)
			"enter":
				if d.resolved:
					d.t = d.finish_at()
					d.state = Drill.REVIEW
	if before != d.state:
		ui.hits.clear()
	ui.queue_redraw()
