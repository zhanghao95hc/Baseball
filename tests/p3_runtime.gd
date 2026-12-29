## Godot viewport acceptance. Step the actual controller at 120 Hz between
## screenshots so a slow GPU cannot move a key press across a tag.
extends Node
const Duel = preload("res://simulation/duel.gd")
const DIR := "res://.p3-captures/"
var game
var d: Duel
var failures := []
var checks := 0
var frame := 0
var audio_bytes := PackedByteArray()

func _check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures.append(title)
		push_error(title)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	get_viewport().push_input(event,true)

func button(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = true
	get_viewport().push_input(event,true)

func mouse_at(point: Vector3, click := false) -> void:
	var pos: Vector2 = game.camera.unproject_position(point)
	var move := InputEventMouseMotion.new()
	move.position = pos
	get_viewport().push_input(move,true)
	if click:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
		get_viewport().push_input(event,true)

func step(ticks := 1) -> void:
	for i in ticks:
		game._physics_process(1.0/120)

func until(t: float) -> void:
	for i in 3300:
		if d.state==Duel.REVIEW or (d.path and d.live.now>=t):
			break
		step()
	game.render_age(d.t)

func snap(label: String) -> void:
	game.render_age(d.t)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_check(img.save_jpg(DIR+label+".jpg",.95)==OK,label)
	print("P3_FRAME ",label,"  ",d.live.now,"  ",d.match_state.score)

func run(root) -> void:
	game = root
	d = game.duel
	game.set_physics_process(false)
	game.set_process(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	await get_tree().process_frame
	if "--p3-movie" in OS.get_cmdline_user_args():
		await movie()
		get_tree().quit()
		return
	await snap("ready")
	key(KEY_ENTER)
	step(210)
	await snap("take")
	_check(d.match_state.balls==1,"external low pitch called ball")
	step(240)
	await snap("wind")
	until(.34)
	await snap("field")
	key(KEY_A)
	key(KEY_E)
	_check(d.live.runners.selected==3 and d.live.runners.men[11].queued,"queued tag-up")
	until(2.30)
	await snap("fly")
	until(3.65)
	await snap("glove")
	until(3.85)
	await snap("caught")
	until(5.48)
	await snap("relay")
	until(7.02)
	await snap("home")
	until(24)
	_check(d.match_state.score==[2,2] and d.ruling.get("sac_fly",false),"sacrifice fly")
	await snap("tie")
	key(KEY_TAB)
	await snap("book")
	key(KEY_TAB)
	key(KEY_N)
	await snap("continue")
	_check(d.row.left and d.live.runners.batter==15 and d.brain.memory.size()==2,"left batter continues from tie")
	key(KEY_1)
	key(KEY_ENTER)
	button(JOY_BUTTON_A)
	until(4.68)
	button(JOY_BUTTON_DPAD_LEFT)
	button(JOY_BUTTON_RIGHT_SHOULDER)
	until(7.88)
	await snap("tag")
	until(24)
	_check(d.match_state.finished and d.match_state.score==[2,1],"late runner tagged")
	await snap("late")
	key(KEY_2)
	key(KEY_ENTER)
	until(.01)
	key(KEY_A)
	key(KEY_E)
	until(1.36)
	await snap("shortstop")
	until(2.16)
	await snap("second")
	until(3.41)
	await snap("provisional")
	until(24)
	await snap("double")
	_check(d.match_state.score==[2,1] and d.ruling.get("double_play",false) and d.ruling.pending.size()==1,"force third out cancels run")
	key(KEY_3)
	key(KEY_ENTER)
	until(4.12)
	await snap("wall")
	until(24)
	await snap("walkoff")
	_check(d.match_state.score==[2,4],"walk off by three")
	key(KEY_1)
	key(KEY_V)
	await snap("defense")
	key(KEY_ENTER)
	until(.4)
	key(KEY_S)
	key(KEY_W)
	key(KEY_W)
	_check(d.live.throws.request==2,"latest manual request")
	await snap("preset")
	until(24)
	_check(d.live.throws.logbook[0].base==2,"throw second")
	key(KEY_4)
	key(KEY_2)
	await snap("pitch")
	key(KEY_ENTER)
	step(55)
	key(KEY_ESCAPE)
	var power := d.power
	step(10)
	_check(d.power==power and d.paused,"pause preserves power")
	key(KEY_ESCAPE)
	key(KEY_ENTER)
	step(46)
	key(KEY_ENTER)
	step(175)
	await snap("cpu")
	until(24)
	_check(d.decision_log.size()==1,"batter observation logged")
	key(KEY_V)
	key(KEY_4)
	d.rng.seed = 9
	d.chooser.seed = 317
	key(KEY_ENTER)
	step(163)
	await snap("manual")
	var point := d.pitch.contact
	point.z = Duel.F.FRONT
	while d.t<d.pitch.contact_time-Duel.Swing.LEAD[Duel.Swing.NORMAL]:
		step()
	game.render_age(d.t)
	mouse_at(point,true)
	_check(d.swing.mode==Duel.Swing.NORMAL and d.swing.hit,"mouse aim and manual swing")
	until(24)
	_check(d.match_state.version==1,"free pitch actually committed")
	_check(game.lineup.rigs.size()>=12,"nine fielders plus runners")
	var stats := {"engine":Engine.get_version_info().string,"device":RenderingServer.get_video_adapter_name(),
		"resolution":[get_viewport().size.x,get_viewport().size.y],"checks":checks,"failures":failures}
	var report := FileAccess.open(DIR+"runtime.json",FileAccess.WRITE)
	report.store_string(JSON.stringify(stats,"  ")+"\n")
	await get_tree().create_timer(.42).timeout
	print("P3_RUNTIME checks=",checks," errors=",failures," renderer=",RenderingServer.get_video_adapter_name())
	get_tree().quit(0 if failures.is_empty() else 1)

func _mix(_cue: String, wav: AudioStreamWAV) -> void:
	var at := frame*800*2
	var data := wav.data
	audio_bytes.resize(maxi(audio_bytes.size(),at+data.size()))
	for i in range(0,data.size(),2):
		var level := audio_bytes.decode_s16(at+i)+int(data.decode_s16(i)*.82)
		audio_bytes.encode_s16(at+i,clampi(level,-32767,32767))

func movie() -> void:
	game.fx.cue.connect(_mix)
	for take in 4:
		key([KEY_1,KEY_1,KEY_2,KEY_3][take])
		if take==0:
			for i in 31:
				await snap("shot%04d"%frame)
				frame += 1
		key(KEY_ENTER)
		# After the first demo, cut directly to the same second windup.
		if take!=0:
			while d.first:
				d.advance(1.0/120)
		var selected := false
		var sent := false
		var end := 0
		for i in 460:
			if d.path and not selected and take!=3:
				key(KEY_A)
				selected = true
			if selected and not sent and d.live.now>=[.86,4.68,.0][take]:
				key(KEY_E)
				sent = true
			step(4)
			await snap("shot%04d"%frame)
			frame += 1
			if d.state==Duel.REVIEW:
				end += 1
				if end==53:
					break
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 24000
	audio_bytes.resize(frame*800*2)
	wav.data = audio_bytes
	_check(wav.save_to_wav(DIR+"p3.wav")==OK,"write soundtrack")
	print("P3_MOVIE frames=",frame," failures=",failures)
