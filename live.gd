## P3 controller. Reuse practice aiming, stick filtering and pause handling.
extends "res://training.gd"
const Duel = preload("res://simulation/duel.gd")
const Actors = preload("res://actors/live_lineup.gd")
var duel: Duel
var log_visible := false
var trace_count := 0
var observed_play
var trail := PackedVector3Array()
var close_home := false
var board_rows: Array[Label3D] = []
var board_score := []

func _ready() -> void:
	add_child(fx)
	duel = Duel.new(lineup.release_point,Players.RELEASE)
	session = duel
	duel.reset(0,true)
	ui.game = self
	for row in ["AwayLine","HomeLine"]:
		board_rows.append(park.find_child(row,true,false))
	Input.joy_connection_changed.connect(_pad_changed)
	render_age(duel.t)
	var args := OS.get_cmdline_user_args()
	if "--p3-qa" in args or "--p3-movie" in args:
		testing = true
		var probe: Node = load("res://tests/p3_runtime.gd").new()
		add_child(probe)
		probe.call_deferred("run",self)

func _physics_process(dt: float) -> void:
	if not duel or frozen or duel.paused:
		return
	if pad and stick.length()>.14 and duel.scenario==Duel.FREE:
		var v := stick.normalized()*minf(1,(stick.length()-.14)/.86)
		duel.move_cursor(duel.aim+Vector3(v.x*(.5 if duel.batting else -.5),-v.y*.70,0)*(dt/.16))
	duel.advance(dt)
	var play := duel.live
	if observed_play!=play:
		observed_play = play
		trace_count = 0
		trail.clear()
	if play.acquired:
		fx.played["bounce"] = true
	fx.sync(duel)
	while trace_count<play.trace.size():
		var e: Dictionary = play.trace[trace_count]
		trace_count += 1
		if e.type in ["control","throw","tag","arrive"]:
			var cue := "mitt" if e.type in ["control","tag"] else "release" if e.type=="throw" else "bounce"
			fx.played.erase(cue)
			fx._play(cue)
	if duel.path and play.tick%2==0:
		trail.append(play.ball)
		if trail.size()>13:
			trail.remove_at(0)

func render_age(age: float) -> void:
	visual_time = age
	var state := duel.match_state
	if state.score!=board_score:
		board_score = state.score.duplicate()
		for i in 2:
			board_rows[i].text = "%s      %d   %d   %d   -   -   -   -   -   -     %d   -"%[
				state.teams[i],state.lines[0][i],state.lines[1][i],state.lines[2][i],state.score[i]]
	(lineup as Actors).present_play(duel,age)
	tracking = duel.path!=null and duel.live.now>=.115
	if tracking:
		_broadcast()
	else:
		set_view(0 if duel.batting else 1)
		if duel.batting and duel.row.left:
			camera.position.x *= -1
			camera.rotation.y *= -1
		elif not duel.batting:
			camera.position.x = 2.0
			camera.look_at(Vector3(.21,-.37,0))
	ui.queue_redraw()

func _broadcast(subject: Duel = null) -> void:
	var p := subject.live if subject else duel.live
	var ball := p.ball
	var flat := Vector3(ball.x,0,ball.z)
	var distance := flat.length()
	var flow := p.throws
	var plate: bool = flow.guard==4 or (flow.target==4 and not flow.leg.is_empty() and flow.leg.receiver==p.field.positions.C)
	camera.cull_mask = 3
	close_home = plate and distance<13
	if close_home:
		var zoom_in := smoothstep(0,13,distance)
		var center := Vector3(-.68,.9,-.62).lerp(flat*.39+Vector3.UP*1.4,zoom_in)
		camera.position = center+Vector3(-5.6,4.7,6.3)*(1+1.6*zoom_in)
		camera.fov = 40
		camera.look_at(center)
		return
	var deep := smoothstep(28,77,distance)
	var point := Vector3(0,1,-14).lerp(flat,.39+.51*deep)
	point.y = maxf(1,ball.y*.60)
	if p.acquired and flow.target and flow.target!=4:
		point = point.lerp(Duel.Live.D.BAG[flow.target],.24)
	camera.position = point+Vector3(-4,28+deep*2+ball.y*.23,30+deep*6)
	camera.look_at(point)
	camera.fov = 53.0-deep*10.0

func _unhandled_input(ev: InputEvent) -> void:
	if not duel or (frozen and not testing):
		return
	var cmd := ""
	var in_field := duel.path!=null and duel.state==Drill.PLAY
	if ev is InputEventKey and ev.pressed and not ev.echo:
		pad = false
		cmd = {KEY_D:"base1",KEY_W:"base2",KEY_A:"base3",KEY_S:"base4",KEY_E:"advance",
			KEY_Q:"return",KEY_R:"all",KEY_4:"s3",KEY_TAB:"book",KEY_V:"switch",KEY_N:"continue",
			KEY_F3:"leave",KEY_BACKSPACE:"menu",KEY_UP:"prev",KEY_DOWN:"next"}.get(ev.keycode,"")
	elif ev is InputEventJoypadButton and ev.pressed:
		pad = true
		if in_field:
			cmd = {JOY_BUTTON_DPAD_RIGHT:"base1",JOY_BUTTON_DPAD_UP:"base2",JOY_BUTTON_DPAD_LEFT:"base3",
				JOY_BUTTON_DPAD_DOWN:"base4",JOY_BUTTON_RIGHT_SHOULDER:"advance",
				JOY_BUTTON_LEFT_SHOULDER:"return",JOY_BUTTON_Y:"all"}.get(ev.button_index,"")
		elif duel.ready():
			cmd = {JOY_BUTTON_Y:"switch",JOY_BUTTON_X:"continue",JOY_BUTTON_B:"menu" if duel.state!=Drill.AIM else "cancel"}.get(ev.button_index,"")
			if duel.state in [Drill.READY,Drill.REVIEW]:
				cmd = {JOY_BUTTON_DPAD_RIGHT:"next",JOY_BUTTON_DPAD_LEFT:"prev",
					JOY_BUTTON_DPAD_DOWN:"next",JOY_BUTTON_DPAD_UP:"prev"}.get(ev.button_index,cmd)
		if ev.button_index==JOY_BUTTON_BACK:
			cmd = "book"
	if cmd!="":
		act(cmd)
		get_viewport().set_input_as_handled()
	else:
		super(ev)

func act(cmd: String) -> void:
	var d := duel
	if cmd in ["mute","unbunt","unfocus"]:
		super(cmd)
		return
	if cmd=="book" or log_visible:
		if cmd in ["book","pause","cancel","enter","primary","menu"]:
			log_visible = not log_visible
			d.paused = log_visible
		return
	if cmd=="leave" and (d.paused or d.ready()):
		get_tree().change_scene_to_file.call_deferred("res://training.tscn")
		return
	if cmd=="menu":
		d.paused = false
		d.reset(0,d.batting)
	elif d.paused or cmd in ["pause","resume"]:
		super(cmd)
	elif d.state==Drill.PLAY and d.settled>=0 and cmd in ["enter","primary"] and not d.first:
		d.state = Drill.REVIEW
	elif d.state==Drill.PLAY and d.path:
		_field_input(cmd)
	elif d.ready():
		var selecting := d.state in [Drill.AIM,Drill.SELECT]
		if cmd=="switch" or cmd=="change":
			if d.scenario==Duel.FREE and not d.match_state.finished:
				d.batting = not d.batting
				d.ready_pitch()
			else:
				d.reset(d.scenario,not d.batting)
		elif cmd=="continue" and d.state==Drill.REVIEW:
			d.continue_free()
		elif cmd in ["s0","s1","s2","s3","prev","next"]:
			var index := int(cmd.right(1)) if cmd.begins_with("s") else (d.kind if selecting else d.scenario)+(1 if cmd=="next" else -1)
			if selecting:
				if cmd!="s3":
					d.select(index)
			else:
				d.reset(posmod(index,4),d.batting)
		elif cmd in ["enter","primary","press","all"]:
			if d.state==Drill.AIM:
				d.press()
			elif cmd!="press" or not d.batting:
				d.start()
		elif cmd=="cancel":
			d.cancel()
	elif cmd in ["primary","press","enter","power","bunt","focus"] and d.scenario==Duel.FREE:
		if cmd=="enter" and d.state in [Drill.CHARGE,Drill.RETURNING]:
			d.press()
		elif cmd!="enter":
			super(cmd)
	ui.hits.clear()
	ui.queue_redraw()

func _field_input(cmd: String) -> void:
	var play := duel.live
	if play.result.status!="live":
		return
	var runners := play.runners
	if cmd.begins_with("base"):
		var base := int(cmd.right(1))
		if not duel.batting:
			play.throws.choose(base)
		elif not runners.select(base%4):
			duel.set_notice("该垒没有可选跑者")
	elif duel.batting and cmd=="all":
		runners.select(-1)
	elif duel.batting and cmd in ["advance","return"]:
		runners.command(cmd=="advance",play.now)
		if runners.message!="":
			duel.set_notice(runners.message)
