## Real main scene, mouse/keyboard and pad events. QA has its own local data.
extends "res://tests/p4_runtime.gd"
const P = preload("res://simulation/showcase.gd")
const ROOT := "res://.p5-captures/"

func shot(label: String) -> void:
	paint()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img.save_jpg(ROOT+label+".jpg",.94)==OK,label)
	captured[label] = true
	print("P5_FRAME ",label," ",g.page)

func drag(x: float,down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = Vector2(x,g.ui.scrub.get_center().y)
	ev.pressed = down
	get_viewport().push_input(ev,true)

func fingerprint(q: P) -> Array:
	return [q.match_state.score,q.match_state.version,q.match_state.cursor,q.match_state.bases,
		q.talents.remaining,q.talents.spent,q.talents.active,q.brain.memory,q.rng.state,
		q.chooser.state,q.sensor.state,q.t,q.commands,q.recorded.size()].duplicate(true)

func inspect_clip() -> void:
	var snap_before := fingerprint(g.quick)
	check(g.page=="replay" and g.quick.paused,"automatic highlight")
	if g.page!="replay": return
	tick(25)
	await shot("replay")
	for i in 3:
		drag(260+i*524,true)
		var motion := InputEventMouseMotion.new()
		motion.position = Vector2(1615-i*342,808)
		get_viewport().push_input(motion,true)
		drag(motion.position.x,false)
		check(not g.playing and not g.auto_clip,"scrub")
		for j in i+1: navigate("rate")
		check(g.rate_index==i,"rates")
		navigate(["release","contact","touch"][i])
		tick(9)
		await shot("seek"+str(i))
		check(fingerprint(g.quick)==snap_before,"T09 drag and seek")
		key(KEY_ESCAPE)
		check(g.page=="pitch_result" and snap_before==fingerprint(g.quick),"T09 return")
		joy = i==1
		key(KEY_V,JOY_BUTTON_X)
		joy = false
		check(g.page=="replay","manual replay")
	navigate("return_clip")
	check(snap_before==fingerprint(g.quick),"T09 skip and return")

func skip_intro() -> void:
	if g.page=="cut": confirm()

func retry() -> void:
	navigate("retry")
	skip_intro()
	var q: P = g.quick
	check(q.match_state.bases==[13,12,11] and q.match_state.pitch_count[0]==127 and q.match_state.cursor[1]==3 and q.match_state.score==[4,2],"T10 reset")
	check(not q.talents.spent[1] and q.talents.remaining[0]==3 and q.brain.memory.is_empty(),"T10 reset perks")

func power_stroke() -> void:
	var q: P = g.quick
	confirm()
	for i in 600:
		if q.t>=q.pitch.contact_time-.175-.004: break
		tick()
	paint()
	aim(q.pitch.contact-Vector3.UP*.0265,true,true)

func challenges() -> void:
	navigate("challenges")
	for i in 4: key(KEY_DOWN)
	await shot("challenges")
	confirm()
	check(g.page=="cut" and g.quick.ai_cut=="ace","CPU awakening")
	tick(34)
	await shot("ace")
	confirm()
	await shot("summer")
	key(KEY_H)
	check(g.page=="traits" and g.quick.paused,"published ability conditions")
	await shot("traits")
	confirm()
	key(KEY_F)
	check(g.page=="cut" and g.quick.talents.active[1]=="summer","player awakening")
	tick(68)
	await shot("awakening")
	tick(64)
	check(g.page=="" and g.quick.t<0,"automatic cut end")
	power_stroke()
	wait_verdict()
	print("P5_SWING ",g.quick.swing.delta_ms," ",g.quick.swing.exit_speed," ",g.quick.ruling.call," ",g.quick.match_state.score)
	check(g.quick.match_state.score==[4,6] and g.quick.result.get("pass",false),"T10 four runs")
	await inspect_clip()
	await shot("slam")
	confirm()
	await shot("stage")
	check(g.page=="stage_end" and g.records.cleared(4),"F5 clear")
	navigate("review_call")
	await shot("history")
	navigate("watch")
	tick(30)
	key(KEY_ESCAPE)
	navigate("back")
	check(g.page=="stage_end","history back")
	retry()
	confirm()
	wait_verdict()
	check(g.page=="pitch_result" and g.quick.match_state.score==[4,3],"T10 walk")
	confirm()
	check(g.quick.row.name=="真帆" and g.quick.match_state.bases==[24,13,12],"T10 next batter")
	await shot("walk")
	key(KEY_ESCAPE)
	navigate("restart")
	navigate("yes")
	skip_intro()
	confirm()
	tick(151)
	paint()
	aim(Vector3(.275,1.14,0),true,true)
	wait_verdict()
	check(g.quick.match_state.score==[4,2] and not g.quick.result.get("pass",true),"T10 strikeout")
	confirm()
	await shot("failure")
	navigate("pick")
	for i in [0,1,2,3]:
		navigate("stage"+str(i))
		skip_intro()
		check(g.quick.chapter==i and g.page=="","scene "+str(i))
		if i==1:
			joy = true
			key(KEY_T,JOY_BUTTON_Y)
			joy = false
			check(g.quick.stealing,"pad steal")
		await shot("stage"+str(i))
		if i==1:
			confirm()
			tick(240)
			await shot("steal")
			wait_verdict()
			check(g.quick.ruling.status=="committed","steal resolved")
		if i==0:
			confirm()
			wait_verdict()
			check(g.page=="replay","F5 walkoff")
			tick(700)
			check(g.page=="pitch_result","auto clip complete")
		key(KEY_ESCAPE)
		navigate("quit")
		navigate("yes")
	key(KEY_ESCAPE)

func defense() -> void:
	# Seeded fixtures enter the normal challenge controller. The fielder,
	# movement, path, reception and umpire use the normal input path.
	g.opt.strong = true
	for test in [5,62]:
		var style := "jump" if test==5 else "dive"
		g._new_challenge(2,test)
		key(KEY_1)
		confirm()
		confirm()
		confirm()
		for i in 1400:
			if g.quick.prompt!="" or g.page!="": break
			tick()
		check(g.quick.prompt==style,"offered "+style)
		await shot(style+"_prompt")
		joy = test==5
		key(KEY_SPACE,JOY_BUTTON_X)
		joy = false
		check(g.quick.live.field.acrobat==11,"accepted "+style)
		tick(30)
		await shot(style)
		wait_verdict()
		check(g.quick.live.field.landed and g.quick.ruling.caught,"real "+style+" catch")
		if g.page=="replay":
			check(g.tape.highlight=="极限接杀","catch replay")
			check(g.tape.caught_at>g.clip_start and g.tape.caught_at<g.clip_end,"auto clip includes catch")
			g._scrub(g.tape.caught_at)
			var gap: float = g.cards[g.clip_team].rigs[11].pocket.global_position.distance_to(g.ghost.live.ball)
			print("P5_GLOVE ",style," ",gap)
			release_errors[style] = gap
			check(gap<.05,"glove alignment")
			await shot(style+"_replay")
			key(KEY_ESCAPE)
		elif g.page!="pitch_result": check(false,"missing verdict")
	g._title()
	g.opt.strong = false

func complete_challenges() -> void:
	# Win the remaining three from their default saved starting states.
	navigate("challenges")
	for i in [1,2,3]:
		navigate("stage"+str(i))
		for j in 12:
			skip_intro()
			if g.quick.batting:
				power_stroke()
			else:
				key(KEY_1)
				confirm()
				confirm()
				confirm()
			for step in 3000:
				if g.page!="": break
				if g.quick.prompt!="": key(KEY_SPACE)
				tick()
			if g.page=="replay": key(KEY_ESCAPE)
			if g.page!="pitch_result": break
			confirm()
			if g.page=="stage_end": break
		check(g.page=="stage_end" and g.quick.result.get("pass",false),"win challenge "+str(i))
		if g.page!="stage_end":
			g._title()
			return
		navigate("pick")
	await shot("progress")
	for i in 5: check(g.records.cleared(i),"earned "+str(i))
	key(KEY_ESCAPE)

func feature_match() -> void:
	var q: P = g.quick
	var halves := []
	for i in 160:
		skip_intro()
		if g.page!="": break
		var before := q.match_state.version
		var side: Array = [q.match_state.inning,q.match_state.side]
		if not halves.has(side): halves.append(side)
		if q.talents.options(q.match_state,q.player_side).size():
			key(KEY_F)
			skip_intro()
		if q.batting:
			if q.can_steal(): key(KEY_T)
			if i%2: power_stroke()
			else: confirm()
		else:
			key(KEY_1)
			confirm()
			tick(57)
			confirm()
			tick(47)
			confirm()
		wait_verdict()
		if g.page=="replay": key(KEY_ESCAPE)
		check(g.page=="pitch_result" and q.match_state.version==before+1,"full match pitch "+str(i))
		if g.page!="pitch_result": break
		confirm()
		if g.page=="change": confirm()
		if g.page=="finish":
			confirm()
			break
	check(g.page=="box" and q.match_state.finished and halves.size()>=5,"feature game through box score")
	if g.page!="box": return
	await shot("box")
	var score := fingerprint(q)
	navigate("watch")
	tick(50)
	await shot("turn")
	key(KEY_ESCAPE)
	check(g.page=="box" and score==fingerprint(q),"T09 postgame")
	stats.append({"score":q.match_state.score,"halves":halves,"pitches":q.match_state.version,"abilities":q.ability_log})

func competition() -> void:
	navigate("derby")
	await shot("derby")
	navigate("derby_start")
	for i in 30:
		if g.page=="derby_end": break
		if i==0:
			check(not g.quick.predict and not g.quick.allow_focus and not g.quick.horizontal,"derby standard")
			await shot("machine")
		if i%2==0: power_stroke()
		else: confirm()
		wait_verdict()
		check(g.page=="derby_ball","derby ball")
		if i==0: await shot("distance")
		confirm()
	check(g.page=="derby_end" and g.quick.distances.size()==10,"ten valid")
	await shot("round")
	navigate("board")
	await shot("rank")
	check(g.records.boards[0].size()==1 and g.records.boards[1].is_empty(),"isolated records")
	navigate("division")
	navigate("back")
	navigate("derby_start")
	check(g.quick.horizontal and g.quick.allow_focus,"assisted")
	key(KEY_ESCAPE)
	navigate("quit")
	navigate("yes")

func run(root,_soak: bool) -> void:
	g = root
	g.replay_seed = 6524
	g.set_physics_process(false)
	g.set_process(false)
	await get_tree().process_frame
	navigate("skip")
	await shot("title")
	await challenges()
	await complete_challenges()
	await defense()
	await competition()
	navigate("train")
	for i in 5: navigate("course")
	await shot("training")
	navigate("work")
	await shot("knuckle")
	check(g.quick.pitch.kind==6,"seven courses")
	confirm()
	wait_verdict()
	var samples: PackedVector3Array = g.quick.pitch.samples.duplicate()
	navigate("repeat")
	check(samples==g.quick.pitch.samples,"repeat knuckle")
	key(KEY_ESCAPE)
	navigate("end_drill")
	if g.page=="drill_end": navigate("back")
	key(KEY_ESCAPE)
	navigate("settings")
	navigate("keys")
	navigate("special_keys")
	await shot("special_keys")
	navigate("steal")
	key(KEY_J)
	check(g.profile.code("steal",false)==KEY_J,"rebind steal")
	navigate("watch")
	key(KEY_K)
	check(g.profile.code("watch",false)==KEY_K,"rebind replay")
	navigate("restore")
	check(g.profile.code("steal",false)==KEY_T,"reset defaults")
	navigate("back")
	navigate("back")
	navigate("back")
	navigate("quick")
	navigate("features")
	navigate("light")
	navigate("easy")
	navigate("easy")
	await shot("features")
	navigate("lineup")
	navigate("play")
	check(g.quick.features and g.quick.brain.level==2,"custom game")
	await feature_match()
	g.ambient.wind.stop()
	g.ambient.cheer.stop()
	g.ambient.voice.stop()
	await get_tree().create_timer(.5).timeout
	var result := JSON.stringify({"checks":checks,"frames":captured.size(),"errors":errors,
		"match":stats,"glove_gap_m":release_errors,"gpu":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string})
	var f := FileAccess.open(ROOT+"runtime.json",FileAccess.WRITE)
	f.store_line(result)
	f.close()
	print("P5_RUNTIME ",result)
	get_tree().quit(0 if errors.is_empty() else 1)
