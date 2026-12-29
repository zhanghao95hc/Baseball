## Viewport acceptance through the main scene. No snapshots or input events
## touch the normal user profile. --p4-soak keeps the normal engine clock.
extends Node
const Match = preload("res://simulation/quick_game.gd")
const DIR := "res://.p4-captures/"
const DT := 1.0/120
var g
var errors := []
var checks := 0
var joy := false
var stats := []
var captured := {}
var times := PackedFloat64Array()
var release_errors := {}
var start_time := 0
var last_time := 0
var memory := []
var switches := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)

func key(code: int, gamepad := -1) -> void:
	var e: InputEvent
	if joy and gamepad>=0:
		e = InputEventJoypadButton.new()
		e.button_index = gamepad
	else:
		e = InputEventKey.new()
		e.keycode = code
	e.pressed = true
	get_viewport().push_input(e,true)
	e.pressed = false
	get_viewport().push_input(e,true)

func confirm() -> void:
	key(KEY_ENTER,JOY_BUTTON_A)

func navigate(id: String) -> void:
	var index: int = g.items().find(id)
	if index<0:
		check(false,"missing "+id+" on "+g.page)
		return
	for i in 20:
		if g.cursor==index:
			break
		key(KEY_DOWN,JOY_BUTTON_DPAD_DOWN)
	confirm()

func aim(pos: Vector3, click := false, power := false) -> void:
	pos.z = Match.F.FRONT
	var p: Vector2 = g.camera.unproject_position(pos)
	var ev := InputEventMouseMotion.new()
	ev.position = p
	get_viewport().push_input(ev,true)
	if click:
		var hit := InputEventMouseButton.new()
		hit.button_index = MOUSE_BUTTON_RIGHT if power else MOUSE_BUTTON_LEFT
		hit.pressed = true
		hit.position = p
		get_viewport().push_input(hit,true)

func tick(n := 1) -> void:
	for i in n:
		g._physics_process(DT)

func paint() -> void:
	g._process(0.0)
	g.ui.queue_redraw()

func snap(label: String) -> void:
	if captured.has(label):
		return
	captured[label] = true
	paint()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img.save_jpg(DIR+label+".jpg",.95)==OK,label)
	print("P4_FRAME ",label," ",g.page)

func wait_verdict() -> void:
	for i in 3500:
		if g.page!="":
			return
		tick()
	check(false,"stalled on pitch")

func lessons() -> void:
	await snap("welcome")
	navigate("begin")
	for i in 3:
		check(g.page=="" and g.lesson==i,"lesson "+str(i))
		await snap("lesson"+str(i))
		if i==1:
			for miss in 3:
				confirm()
				wait_verdict()
				check(not g.pass_lesson and g.misses==miss+1,"lesson retry")
				confirm()
			check(g.quick.pace==2 and g.quick.predict,"A3 slow retry after three misses")
		confirm()
		if i==1:
			while g.quick.t<g.quick.pitch.contact_time-.145:
				tick()
			paint()
			aim(g.quick.pitch.contact,true)
		wait_verdict()
		await snap("learn"+str(i))
		check(g.pass_lesson,"pass "+str(i))
		confirm()
	check(g.page=="setup","tutorial exit")
	key(KEY_ESCAPE)

func run(root,soak: bool) -> void:
	g = root
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	g.replay_seed = 6524
	if soak:
		await endurance()
		return
	g.set_physics_process(false)
	g.set_process(false)
	await get_tree().process_frame
	await lessons()
	await snap("title")
	var empty := InputEventMouseButton.new()
	empty.position = Vector2(1000,80)
	empty.pressed = true
	empty.button_index = MOUSE_BUTTON_LEFT
	get_viewport().push_input(empty,true)
	check(g.page=="title","empty space leaves title open")
	navigate("quick")
	await snap("setup")
	navigate("lineup")
	await snap("card")
	confirm()
	await snap("pitch")
	await contest(false)
	if g.page=="box":
		navigate("point")
		await snap("point")
		var saved: Dictionary = g.final_page.sample
		var score: Array = g.final_page.scores.duplicate()
		var history: Array = g.match_game.ump.book.history().duplicate(true)
		navigate("rehearse")
		check(g.quick.pitch==saved.pitch and g.quick.pitch.samples==saved.pitch.samples,"H2 exact pitch reuse")
		await snap("rehearse")
		confirm()
		wait_verdict()
		navigate("end_drill")
		check(g.page=="details" and g.match_game.match_state.score==score and g.match_game.ump.book.history()==history,"H2 retained result")
		key(KEY_ESCAPE)
		joy = true
		navigate("reverse")
		check(g.quick.player_side==0 and g.quick.match_state.version==0 and g.quick.brain.memory.is_empty(),"reversed rematch")
		await contest(true)
	if g.page=="box":
		navigate("again")
		check(g.quick.match_state.score==[0,0] and g.quick.recorded.is_empty(),"reset match")
		key(KEY_ESCAPE,JOY_BUTTON_START)
		navigate("quit")
		navigate("no")
		check(g.page=="pause","cancel quit")
		navigate("quit")
		navigate("yes")
		check(g.page=="title","return title")
		joy = false
		navigate("quick")
		navigate("school")
		navigate("easy")
		navigate("lineup")
		confirm()
		check(g.quick.school==0 and g.quick.player_side==0 and g.quick.assist,"Baijia away assisted")
		await contest(false)
		navigate("reverse")
		check(g.quick.school==0 and g.quick.player_side==1,"Baijia home")
		await contest(true)
		navigate("title")
		joy = false
		navigate("train")
		await snap("training")
		for i in 3:
			navigate("course")
		navigate("work")
		for ball in 10:
			confirm()
			if ball%3:
				while g.quick.t<g.quick.pitch.contact_time-.145:
					tick()
				paint()
				aim(g.quick.pitch.contact,true)
			wait_verdict()
			navigate("more")
		check(g.page=="drill_end" and g.quick.group.size()==10 and g.quick.hits>0,"mixed ten")
		await snap("stats")
		navigate("back")
		navigate("back")
		navigate("settings")
		await snap("settings")
		navigate("keys")
		await snap("keys")
		navigate("book")
		key(KEY_H)
		check(g.profile.code("book",false)==KEY_H,"change key")
		navigate("back")
		navigate("back")
		navigate("quick")
		navigate("lineup")
		confirm()
		key(KEY_TAB)
		check(g.page=="","old binding removed")
		key(KEY_H)
		check(g.page=="history","rebound pause")
		key(KEY_H)
		check(g.page=="","resume through rebound key")
		key(KEY_ESCAPE)
		navigate("settings")
		navigate("assist")
		navigate("auto")
		navigate("back")
		navigate("back")
		confirm()
		check(not g.quick.prefs.auto and g.quick.live.throws.manual,"persist change while paused")
		g.testing = false
		g._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		g.testing = true
		check(g.page=="pause","focus lost")
		g._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
		check(g.page=="pause","focus restored requires confirmation")
		confirm()
		key(KEY_1)
		var stick_event := InputEventJoypadMotion.new()
		stick_event.axis = JOY_AXIS_LEFT_X
		stick_event.axis_value = .05
		var old: Vector3 = g.quick.aim
		get_viewport().push_input(stick_event,true)
		tick(3)
		check(g.quick.aim==old,"left stick dead zone")
		stick_event.axis_value = .7
		get_viewport().push_input(stick_event,true)
		tick(4)
		check(g.quick.aim.x<old.x,"pitch aim follows left stick")
		key(KEY_ESCAPE)
		navigate("settings")
		navigate("size")
		navigate("size")
		check(g.value("keys")=="" and g.profile.code("book",false)==KEY_H,"bindings remain in submenu")
		await snap("large")
		check(g.opt.size==2,"150 percent menu")
		navigate("back")
		navigate("restart")
		navigate("yes")
		check(g.quick.match_state.version==0 and not g.quick.paused,"restart via pause")
		g._notification(NOTIFICATION_WM_CLOSE_REQUEST)
		check(g.page=="confirm" and g.pending=="exit" and g.quick.paused,"window exit confirmation")
		navigate("no")
		check(g.page=="pause" and g.quick.paused,"cancel window close without resuming")
	g.ambient.wind.stop()
	g.ambient.cheer.stop()
	g.ambient.voice.stop()
	await get_tree().create_timer(.5).timeout
	save("runtime",{"checks":checks,"matches":stats,"errors":errors,"frames":captured.size(),
		"release_errors_m":release_errors,"gpu":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string})
	get_tree().quit(0 if errors.is_empty() else 1)

func save(title: String,data: Dictionary) -> void:
	var f := FileAccess.open(DIR+title+".json",FileAccess.WRITE)
	f.store_string(JSON.stringify(data,"  ")+"\n")
	f.close()
	print("P4_",title.to_upper()," ",JSON.stringify(data))

func contest(pad: bool) -> void:
	joy = pad
	var q: Match = g.quick
	var halves := []
	var paused := false
	var unplug := false
	for number in 200:
		if g.page!="" or q.match_state.finished:
			break
		var s := q.match_state
		if not release_errors.has(q.pitcher_row.name):
			var gap: float = g.lineup.release_point.distance_to(q.origin)
			check(g.lineup.release_point.abs().distance_to(Match.STANCE.abs())<.0001,"simulation fixture agrees with rig")
			release_errors[q.pitcher_row.name] = gap
			check(gap<.05,"release anchor "+q.pitcher_row.name+" "+str(gap))
		var before := s.version
		var side := s.side
		if not halves.has([s.inning,side]):
			halves.append([s.inning,side])
		if q.batting:
			await snap("bat"+str(int(q.row.left)))
			confirm()
			var drive := q.school==0 and not pad
			while q.t<q.pitch.contact_time-(.175 if drive else .145):
				tick()
			if drive:
				paint()
				aim(q.pitch.contact-Vector3.UP*.020,true,true)
			elif number%4!=2:
				if pad:
					confirm()
				else:
					aim(q.pitch.contact,true)
		else:
			key(KEY_1,JOY_BUTTON_DPAD_LEFT)
			await snap("target"+str(int(q.pitcher_row.left)))
			confirm()
			tick(57)
			if not paused:
				key(KEY_ESCAPE,JOY_BUTTON_START)
				var locked := q.power
				tick(20)
				await snap("pause")
				check(g.page=="pause" and is_equal_approx(locked,q.power),"T05 charge suspended")
				confirm()
				paused = true
			confirm()
			tick(47)
			confirm()
			await snap("wind")
			check(q.state==Match.PLAY,"pitch after charge")
		var sent := false
		for i in 3000:
			if g.page!="":
				break
			tick()
			if q.path and not sent and q.live.now>.3:
				if pad and not unplug:
					g.pad = true
					g._pad_changed(0,false)
					var locked_time := q.t
					tick(24)
					check(g.page=="pause" and q.t==locked_time,"T05 controller unplug")
					confirm()
					unplug = true
				if q.batting:
					key(KEY_S,JOY_BUTTON_DPAD_DOWN)
					check(q.live.runners.selected==0,"select batter-runner")
				else:
					key(KEY_D,JOY_BUTTON_DPAD_RIGHT)
					check(q.live.throws.request==1 or q.live.throws.target==1 or q.live.throws.guard==1,"choose first")
				if q.batting:
					key(KEY_E,JOY_BUTTON_RIGHT_SHOULDER)
				sent = true
				await snap("inplay")
			if q.settled>=0:
				confirm()
		check(g.page=="pitch_result" and s.version==before+1 and q.ump.book.history().size()==s.version,"T05 once on skip "+str(before))
		if g.page!="pitch_result":
			break
		await snap("call")
		confirm()
		if g.page=="change":
			await snap("change")
			confirm()
		if g.page=="finish":
			await snap("finish_win" if s.winner>=0 else "finish")
			confirm()
			await snap("box_win" if s.winner>=0 else "box")
			break
	check(q.match_state.finished and q.match_state.inning==3 and halves.size()>=5,"T06 complete")
	check(not pad or unplug,"unplug event exercised")
	stats.append({"pad":pad,"team":q.school,"side":q.player_side,"easy":q.assist,"halves":halves,"score":q.match_state.score,"pitches":q.match_state.version})

func endurance() -> void:
	await RenderingServer.frame_post_draw
	var boot := Time.get_ticks_msec()
	navigate("skip")
	navigate("quick")
	navigate("lineup")
	confirm()
	await RenderingServer.frame_post_draw
	start_time = Time.get_ticks_usec()
	last_time = start_time
	var initial_memory := OS.get_static_memory_usage()
	var pitch_count := 0
	var games := 0
	var next_sample := 60
	var after_switch := 0
	var worst := 0.0
	var changing := false
	var out := FileAccess.open(DIR+"frames.csv",FileAccess.WRITE)
	out.store_line("usec,change")
	while last_time-start_time<600000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var gap := now-last_time
		last_time = now
		times.append(gap*.001)
		out.store_line("%d,%d"%[gap,int(changing or after_switch>0)])
		if changing or after_switch>0:
			worst = maxf(worst,gap*.001)
			after_switch -= 1
		if now-start_time>=next_sample*1000000:
			print("P4_MINUTE ",next_sample/60," elapsed frames ",times.size()," pitches ",pitch_count)
			out.flush()
			next_sample += 60
		if g.page=="change":
			changing = true
			switches += 1
			confirm()
			after_switch = 10
		elif g.page=="pitch_result":
			if g.quick.ruling.status!="committed":
				check(false,"unsettled pitch")
				break
			pitch_count += 1
			confirm()
		elif g.page=="finish":
			confirm()
		elif g.page=="box":
			games += 1
			g.replay_seed += 57
			navigate("reverse")
		elif g.page=="":
			changing = false
			var q: Match = g.quick
			match q.state:
				Match.READY: confirm()
				Match.SELECT: key(KEY_1)
				Match.AIM: confirm()
				Match.CHARGE:
					if q.power>=.86: confirm()
				Match.RETURNING:
					if q.reading<=.35: confirm()
				Match.PLAY:
					if q.batting and q.swing.mode==0 and not q.resolved and q.t>=q.pitch.contact_time-.144:
						aim(q.pitch.contact,true)
	out.close()
	times.sort()
	for i in 10:
		if g.page=="change":
			confirm()
		if g.page=="finish":
			confirm()
		if g.page=="box":
			navigate("again")
		key(KEY_ESCAPE)
		navigate("restart")
		navigate("yes")
		for j in 5:
			await get_tree().process_frame
		memory.append(OS.get_static_memory_usage())
	var data := {"elapsed":(last_time-start_time)*.000001,"startup_ms":boot,"frames":times.size(),
		"fps":times.size()*1000000.0/(last_time-start_time),"p95":times[int(times.size()*.95)],
		"p99":times[int(times.size()*.99)],"switch_peak_ms":worst,"switches":switches,
		"pitches":pitch_count,"matches":games,"initial_bytes":initial_memory,"restart_bytes":memory,
		"gpu":RenderingServer.get_video_adapter_name(),"resolution":str(get_viewport().size),"errors":errors}
	save("endurance",data)
	g.ambient.wind.stop()
	g.ambient.cheer.stop()
	g.ambient.voice.stop()
	await get_tree().create_timer(.45).timeout
	get_tree().quit(0 if errors.is_empty() else 1)
