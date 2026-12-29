## Run with -- --p1-qa. Keyboard, mouse and pad actions go through the real viewport.
extends Node

const Drill = preload("res://simulation/practice.gd")
const F = preload("res://field/dimensions.gd")
const Swing = preload("res://simulation/swing.gd")
const Zone = preload("res://rules/zone.gd")
const Referee = preload("res://rules/umpire.gd")
const Events = preload("res://rules/events.gd")
const Feed = preload("res://simulation/pitch_events.gd")
const Path = preload("res://simulation/batted_ball.gd")
const Rigs = preload("res://actors/practice_lineup.gd")
const DIR := "res://.p1-captures/"
var game
var d: Drill
var errors: Array[String] = []
var checks := 0
var data := {}
var pending := false
var frame_index := 0
var cues := []
var graphics := true

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)

func _push(ev: InputEvent) -> void:
	get_viewport().push_input(ev,true)

func key(code: Key, pressed := true) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	_push(e)

func button(code: JoyButton, pressed := true) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = code
	e.pressed = pressed
	_push(e)

func mouse(pos: Vector2, click := 0) -> void:
	if click:
		var e := InputEventMouseButton.new()
		e.position = pos
		e.button_index = click
		e.pressed = true
		_push(e)
		e.pressed = false
		_push(e)
	else:
		var e := InputEventMouseMotion.new()
		e.position = pos
		_push(e)

func point(world: Vector3) -> Vector2:
	return game.camera.unproject_position(Vector3(world.x,world.y,F.FRONT))

func until(age: float) -> void:
	for i in 2500:
		if d.t+.0000001>=age or d.state != Drill.PLAY:
			return
		d.advance(1.0/120)
	check(false,"timed out advancing pitch")

func capture(label: String, at := -100.0) -> void:
	game.render_age(d.t if at < -99 else at)
	if not graphics:
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	data.resolution = [img.get_width(),img.get_height()]
	check(img.save_jpg(DIR+label+".jpg",.94)==OK,"write "+label)

func run(root) -> void:
	game = root
	game.frozen = true
	d = game.session
	graphics = DisplayServer.get_name()!="headless"
	data.engine = Engine.get_version_info().string
	data.release = str(game.lineup.release_point)
	data.gpu = RenderingServer.get_video_adapter_name()
	data.renderer = RenderingServer.get_current_rendering_method()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	if graphics:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await get_tree().process_frame
	await get_tree().process_frame
	if "--p1-video" in OS.get_cmdline_user_args():
		await _movie()
		get_tree().quit()
		return
	mouse(point(F.TARGET))
	await capture("ready")
	check(d.state==Drill.READY and game.view==0,"default mode")
	_projection()
	await _pitching()
	await _hitting()
	_focus()
	_group_and_stick()
	await _cadence()
	await _retry_without_hints()
	data.checks = checks
	data.failures = errors
	var f := FileAccess.open(DIR+"runtime.json",FileAccess.WRITE)
	f.store_line(JSON.stringify(data,"  "))
	f.close()
	print(JSON.stringify(data))
	print("P1 RUNTIME OK" if errors.is_empty() else "P1 FAILED")
	get_tree().quit(0 if errors.is_empty() else 1)

func _projection() -> void:
	var error := 0.0
	for corner in F.zone():
		var batter := point(corner)
		mouse(batter)
		error = maxf(error,d.aim.distance_to(corner))
		key(KEY_TAB)
		key(KEY_1)
		check(game.view==1 and d.aim.distance_to(corner)<.0001,"T03 switch")
		var pitcher := point(corner)
		mouse(pitcher)
		error = maxf(error,d.aim.distance_to(corner))
		var center := point(F.TARGET)
		check((pitcher.x-center.x)*corner.x < 0 and Zone.contains(d.aim),"T03 mirrored")
		var hud: Vector2 = game.ui._dot(game.ui._inset_center(),corner,336)
		mouse(hud)
		error = maxf(error,d.aim.distance_to(corner))
		key(KEY_TAB)
		check(d.aim.distance_to(corner)<.0001 and point(corner).distance_to(batter)<.01,"T03 return")
	check(error<.0001,"T03 projection tolerance")
	data.T03_max_error_m = error
	data.B5_actual_cm = []
	for i in 3:
		d.select(i)
		var move := d.pitch.actual_break
		check(move.distance_to(d.pitch.MOVEMENT[i])<.03,"B5 actual hand fit")
		data.B5_actual_cm.append([move.x*100,move.y*100])
	d.select(0)

func _pitching() -> void:
	d.rng.seed = 511
	key(KEY_TAB)
	await capture("select")
	key(KEY_3)
	mouse(point(F.TARGET),MOUSE_BUTTON_RIGHT)
	check(d.state==Drill.SELECT,"cancel slot")
	key(KEY_2)
	var target := Vector3(.128,.677,F.FRONT)
	var pad_point: Vector2 = game.ui._dot(game.ui._inset_center(),target,336)
	mouse(pad_point)
	await capture("pitcher")
	mouse(pad_point,MOUSE_BUTTON_LEFT)
	check(d.state==Drill.CHARGE and d.locked.distance_to(target)<.0001,"lock aim")
	for i in 63:
		d.advance(1.0/120)
	await capture("charge")
	key(KEY_ESCAPE)
	var power := d.power
	d.advance(.5)
	mouse(Vector2.ZERO,MOUSE_BUTTON_LEFT)
	check(d.paused and d.state==Drill.CHARGE and d.power==power,"pause locks meter")
	key(KEY_ESCAPE)
	mouse(pad_point,MOUSE_BUTTON_LEFT)
	mouse(pad_point,MOUSE_BUTTON_RIGHT)
	check(d.state==Drill.RETURNING,"lock strength and ignore cancel")
	for i in 44:
		d.advance(1.0/120)
	await capture("release")
	mouse(pad_point,MOUSE_BUTTON_LEFT)
	check(d.state==Drill.PLAY and d.pitch.kind==1 and d.pitch.custom,"third tap")
	until(.15)
	await capture("throw")
	until(8)
	await capture("pitch_report")
	var thrown := d.pitch
	data.custom = {"seed":thrown.roll_seed,"planned":str(thrown.planned),"offset":str(thrown.offset),"actual":str(thrown.actual),"p":thrown.power,"e":thrown.error}
	check(d.state==Drill.REVIEW and thrown.planned.distance_to(thrown.actual)<=thrown.dispersion,"B4 report")
	key(KEY_R)
	check(d.batting and d.pitch==thrown and d.pitch.samples==thrown.samples and game.view==0,"F6 exact custom retry")
	until(8)
	check(d.swing.mode==Swing.TAKE and not d.path,"take")
	key(KEY_TAB)
	button(JOY_BUTTON_DPAD_RIGHT)
	button(JOY_BUTTON_A)
	for i in 168:
		d.advance(1.0/120)
	check(d.state==Drill.PLAY and d.power==1 and d.reading==0,"B4 both timeouts")
	until(8)
	key(KEY_TAB)

func _hitting() -> void:
	key(KEY_1)
	key(KEY_F)
	key(KEY_G)
	key(KEY_V)
	check(not d.predict and not d.rhythm and d.pace==1,"F6 independent toggles")
	key(KEY_F)
	key(KEY_G)
	key(KEY_V)
	check(d.pace==2,"F6 .65")
	key(KEY_V)
	key(KEY_ENTER)
	var center := point(d.pitch.contact)
	mouse(center,MOUSE_BUTTON_LEFT)
	check(d.swing.mode==Swing.TAKE and d.notice=="等出手","B2 early input ignored")
	until(.165)
	await capture("read")
	until(.289)
	mouse(center,MOUSE_BUTTON_LEFT)
	mouse(point(F.zone()[2]))
	mouse(point(F.zone()[1]),MOUSE_BUTTON_RIGHT)
	check(d.swing.mode==Swing.NORMAL and d.aim==d.swing.aim and d.aim.distance_to(F.TARGET)<.03,"B2 single locked input")
	until(d.pitch.contact_time)
	await capture("contact",d.pitch.contact_time)
	var rig := game.lineup as Rigs
	data.barrel_gap_m = rig.contact_separation
	check(rig.contact_separation<=.075 and rig.ball.position.distance_to(rig.barrel_point)<.075,"G3 barrel")
	check(d.path!=null and d.swing.barrel(),"B3 barrel response")
	until(d.pitch.contact_time+.093)
	await capture("follow")
	until(d.pitch.contact_time+.86)
	await capture("flight")
	until(10)
	await capture("hit_report")
	key(KEY_R)
	check(d.pitch==d.previous and d.swing.mode==Swing.TAKE and d.path==null,"F6 repeat")
	mouse(point(F.TARGET))
	until(.10)
	key(KEY_SHIFT)
	until(.29)
	key(KEY_SHIFT,false)
	check(d.swing.mode==Swing.TAKE,"B2 withdraw bunt")
	until(.30)
	key(KEY_SHIFT)
	until(.45)
	await capture("bunt",d.pitch.contact_time)
	check(d.path!=null and d.swing.mode==Swing.BUNT and d.swing.exit_speed<9,"B3 bunt")
	key(KEY_SHIFT,false)
	until(10)
	key(KEY_3)
	key(KEY_ENTER)
	mouse(point(d.pitch.contact-Vector3(0,.02,0)))
	until(d.pitch.contact_time-.18)
	var where := point(d.pitch.contact-Vector3(0,.02,0))
	mouse(where,MOUSE_BUTTON_RIGHT)
	until(d.pitch.contact_time+.1)
	check(d.path!=null and d.swing.mode==Swing.POWER and d.swing.exit_speed>37,"B3 power")
	await capture("power",d.pitch.contact_time)
	until(10)
	key(KEY_2)
	key(KEY_ENTER)
	until(.18)
	mouse(point(F.zone()[0]),MOUSE_BUTTON_LEFT)
	until(10)
	await capture("miss")
	check(not d.path and not d.swing.hit and d.swing.mode==Swing.NORMAL,"B3 miss")
	key(KEY_Q)
	await capture("stats")
	key(KEY_ENTER)
	check(not d.paused and d.state==Drill.REVIEW,"close stats")
	key(KEY_1)
	button(JOY_BUTTON_A)
	until(.27)
	d.move_cursor(F.TARGET)
	button(JOY_BUTTON_X)
	until(.52)
	check(d.swing.mode==Swing.POWER and d.path!=null,"pad power")
	until(10)

func _focus() -> void:
	d.focus.unlimited = false
	for i in 3:
		key(KEY_ENTER)
		key(KEY_SPACE)
		check(not d.focus.used,"T04 before release")
		key(KEY_SPACE,false)
		until(.15)
		key(KEY_SPACE)
		var stamp := d.t
		for j in 12:
			d.advance(1.0/120)
		check(is_equal_approx(d.t-stamp,.065 if i<2 else .1),"T04 actual rate")
		until(1.5)
		check(d.focus.active==0 and d.rate()==1 and d.focus.remaining==maxi(0,1-i),"T04 restored")
		key(KEY_SPACE,false)
	d.focus.unlimited = true
	key(KEY_ENTER)
	until(.1)
	key(KEY_SPACE)
	key(KEY_SPACE,false)
	key(KEY_SPACE)
	check(d.focus.active==0 and d.focus.used,"T04 no double use")
	key(KEY_SPACE,false)
	until(10)

func _axis(value: float) -> void:
	var axis := InputEventJoypadMotion.new()
	axis.axis = JOY_AXIS_LEFT_X
	axis.axis_value = value
	_push(axis)

func _group_and_stick() -> void:
	check(d.group.size()==10 and d.stats().contact=="80%","F6 group ratio")
	game.frozen = false
	game._physics_process(1.0/120)
	check(d.paused and game.show_stats,"F6 automatic group report")
	key(KEY_ENTER)
	game._physics_process(1.0/120)
	check(not d.paused,"F6 dismiss once")
	key(KEY_1)
	mouse(point(F.TARGET))
	_axis(.12)
	for frame in 6:
		game._physics_process(1.0/120)
	check(absf(d.aim.x)<.001,"B1 dead zone")
	_axis(1.0)
	for frame in 20:
		game._physics_process(1.0/120)
	check(is_equal_approx(d.aim.x,.5),"B1 full stick")
	_axis(0.0)
	game._physics_process(1.0/120)
	check(is_equal_approx(d.aim.x,.5),"B1 retain after release")
	key(KEY_TAB)
	key(KEY_2)
	_axis(1.0)
	for frame in 20:
		game._physics_process(1.0/120)
	_axis(0.0)
	check(absf(d.aim.x)<.03,"B1 mirrored stick")
	key(KEY_TAB)
	game.frozen = true

func _retry_without_hints() -> void:
	var previous := d.pitch
	key(KEY_F)
	key(KEY_G)
	key(KEY_R)
	check(d.pitch==previous and not d.rhythm and not d.predict,"F6 unassisted retry")
	until(.29)
	mouse(point(F.TARGET),MOUSE_BUTTON_LEFT)
	until(10)
	check(d.swing.hit and d.group.size()==4,"F6 next group and unaided hit")
	key(KEY_TAB)
	key(KEY_1)
	d.move_cursor(Vector3(.48,1.45,F.FRONT))
	d.start()
	d.press()
	d.advance(.39)
	d.press()
	until(10)
	check(not d.strike_zone,"C2 outside")
	key(KEY_R)
	until(10)
	check(not d.strike_zone and d.stats().hold=="100%","F6 take a ball")
	await capture("take")

func _physics_process(_dt: float) -> void:
	# Inject on an identical 120 Hz timestamp at each display cap.
	if pending and d.t >= 34.0/120-.00001:
		pending = false
		mouse(point(F.TARGET),MOUSE_BUTTON_LEFT)

func _cadence() -> void:
	var rows := []
	var before: Vector3
	for cap in [30,60,120]:
		Engine.max_fps = cap
		key(KEY_1)
		mouse(point(F.TARGET))
		key(KEY_ENTER)
		var contacts_before := d.hits
		pending = true
		game.frozen = false
		var count := 0
		var begin := Time.get_ticks_usec()
		while d.state==Drill.PLAY and count<2500:
			await get_tree().process_frame
			count += 1
		game.frozen = true
		var elapsed := (Time.get_ticks_usec()-begin)*.000001
		check(not pending and d.path!=null and d.state==Drill.REVIEW,"T01 contact at %d"%cap)
		if not d.path:
			continue
		var landing := d.path.landing
		if cap!=30:
			check(landing.distance_to(before)<.00001 and d.swing.hit,"T01 landing")
		check(d.hits-contacts_before==1,"T01 one training credit")
		before = landing
		# Same real pitch path, same injected field sequence, independent match.
		var match_state := Referee.State.new("T01")
		match_state.cursor[0] = 3
		match_state.bases[2] = 1
		var umpire := Referee.new(match_state)
		var packet := umpire.ticket(Feed.ACTIONS[d.swing.mode],Feed.info(d.pitch,d.swing))
		var first := umpire.submit(packet,d.observations)
		check(first.status=="live" and first.fair and umpire.book.teams[0].H==0,"T01 no automatic base hit")
		var verdict := umpire.submit(packet,[Events.at(3.2,"control",11,0,landing),Events.at(3.54,"arrive",1,4),
			Events.at(4.14,"arrive",4,1),Events.at(4.75,"check")])
		check(verdict.status=="committed" and match_state.score==[1,0] and umpire.book.teams[0].H==1,"T01 official credit")
		rows.append({"cap":cap,"observed_fps":count/elapsed,"press_s":d.swing.pressed,"quality":d.swing.quality,"landing":str(landing),"contact_credit":d.hits-contacts_before,"score":match_state.score,"H":umpire.book.teams[0].H})
	data.T01 = rows

func _movie() -> void:
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR+"movie"))
	game.fx.cue.connect(func(kind: String, sound: AudioStreamWAV):
		cues.append([frame_index,sound])
		print("Frame ",frame_index," ",kind))
	d.rng.seed = 511
	mouse(point(F.TARGET))
	await frames(66)
	key(KEY_TAB)
	await frames(38)
	key(KEY_2)
	var target := Vector3(.128,.677,F.FRONT)
	var start: Vector2 = game.ui._inset_center()
	var end: Vector2 = game.ui._dot(start,target,336)
	for i in 48:
		mouse(start.lerp(end,smoothstep(0,40,i)))
		await frames(1)
	mouse(end,MOUSE_BUTTON_LEFT)
	await frames(34)
	mouse(end,MOUSE_BUTTON_LEFT)
	await frames(23)
	mouse(end,MOUSE_BUTTON_LEFT)
	await finish_pitch()
	await frames(72)
	key(KEY_V)
	key(KEY_R)
	var goal := d.pitch.contact-Vector3(0,.019,0)
	var old := d.aim
	for i in 87:
		mouse(point(old.lerp(goal,smoothstep(35,82,i))))
		await frames(1)
	while d.t<.075:
		await frames(1)
	key(KEY_SPACE)
	while d.t < d.pitch.contact_time-.18:
		await frames(1)
	key(KEY_SPACE,false)
	mouse(point(goal),MOUSE_BUTTON_RIGHT)
	await finish_pitch()
	await frames(60)
	key(KEY_V)
	key(KEY_V)
	key(KEY_1)
	mouse(point(F.TARGET))
	await frames(44)
	key(KEY_ENTER)
	while d.t<.145:
		await frames(1)
	key(KEY_SHIFT)
	await finish_pitch()
	key(KEY_SHIFT,false)
	await frames(55)
	key(KEY_Q)
	await frames(92)
	var track := AudioStreamWAV.new()
	track.format = AudioStreamWAV.FORMAT_16_BITS
	track.mix_rate = game.fx.RATE
	var bytes := PackedByteArray()
	bytes.resize(frame_index*800)
	for cue in cues:
		var wave: PackedByteArray = cue[1].data
		var offset: int = cue[0]*800
		for j in range(0,mini(wave.size(),bytes.size()-offset),2):
			var sample := bytes.decode_s16(offset+j)+wave.decode_s16(j)
			bytes.encode_s16(offset+j,clampi(sample,-32768,32767))
	track.data = bytes
	track.save_to_wav(ProjectSettings.globalize_path(DIR+"movie.wav"))
	print("P1 movie frames ",frame_index)

func finish_pitch() -> void:
	for i in 600:
		if d.state!=Drill.PLAY:
			return
		await frames(1)

func frames(n: int) -> void:
	for i in n:
		game.render_age(d.t)
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		image.save_jpg(DIR+"movie/%04d.jpg"%frame_index,.95)
		frame_index += 1
		for sub in 2:
			d.advance(1.0/120)
			game.fx.sync(d)
