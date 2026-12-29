## Main scene acceptance. Use the same viewport input dispatcher as a normal game.
extends "res://tests/p4_runtime.gd"
const ROOT := "res://.p6a-captures/"

func shot(label: String) -> void:
	paint()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img.save_jpg(ROOT+label+".jpg",.94)==OK,label)
	for id in g.items():
		check(id in g.ui.hits,"missing button "+id+" on "+g.page)
	captured[label] = true
	print("P6A_FRAME ",label," ",g.page)

func navigate(id: String) -> void:
	var i: int = g.items().find(id)
	if i<0:
		check(false,"missing "+id+" on "+g.page)
		return
	for j in g.items().size():
		if g.cursor==i: break
		key(KEY_DOWN,JOY_BUTTON_DPAD_DOWN)
	confirm()

func click(id: String) -> void:
	if not g.ui.hits.has(id):
		check(false,"no hit for "+id)
		return
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = g.ui.hits[id].get_center()
	get_viewport().push_input(ev,true)

func entry() -> void:
	navigate("skip")
	g.opt.last = 4
	g._title()
	check(g.items()[g.cursor]=="settings","P5 settings restored to same option")
	g.opt.last = 0
	g._title()
	await shot("title")
	click("club")
	check(g.page=="club_recruit","title enters school")
	navigate("person_31")
	key(KEY_RIGHT)
	navigate("scout")
	check(g.year.d.seen==[31],"scout highlighted player")
	await shot("recruit")
	navigate("admit")
	await shot("home")
	g.opt.size = 2
	await shot("large")
	g.opt.size = 0
	navigate("arrange")
	navigate("starter_2")
	await shot("line")
	navigate("bench_22")
	navigate("apply_line")
	check(g.year.d.order[2]==22,"new starter")
	navigate("arrange")
	navigate("starter_2")
	navigate("bench_13")
	navigate("apply_line")
	check(g.year.d.order[2]==13,"restore catcher")
	navigate("train_team")
	navigate("person_14")
	navigate("person_13")
	navigate("slot")
	for i in 4: navigate("course_type")
	navigate("person_13")
	navigate("person_14")
	await shot("tired")
	navigate("slot")
	navigate("person_14")
	await shot("train")
	navigate("back")
	navigate("leave_club")
	check(g.items()[g.cursor]=="club","return to club entry")
	g.year = g.save_year.restore()
	check(g.year!=null and g.year.d.training[2].ids==[14],"load plan from disk")
	navigate("club")
	navigate("end_turn")
	await shot("confirm")
	confirm()
	var p: Dictionary = g.year.player(14)
	check(p.contact==50 and p.xp.contact==2 and p.fatigue==28,"T11 after turn")
	joy = true
	navigate("players")
	navigate("next_page")
	await shot("bench")
	key(KEY_ESCAPE,JOY_BUTTON_B)
	joy = false
	check(g.page=="club_home","pad back")

func take_plate() -> void:
	navigate("reserve")
	for i in 100:
		if g.page!="club_auto": break
		g._tick_auto(.2)
	check(g.page=="" and g.quick.reason=="已预约接管","reserve only at next plate")
	if g.page!="": return
	key(KEY_L)
	check(g.page=="club_line","dead-ball editor")
	navigate("starter_8")
	navigate("bench_21")
	await shot("relief")
	navigate("apply_line")
	check(19 in g.fixture.unavailable and g.fixture.pitcher_row.name=="成海","new pitcher")
	await shot("manual")
	key(KEY_ESCAPE)
	navigate("let_go")
	for j in 20:
		if g.page!="": break
		if g.fixture.batting: confirm()
		else:
			key(KEY_1)
			confirm()
			tick(57)
			confirm()
			tick(47)
			confirm()
		if j==0:
			tick(144)
			await shot("release")
			g.render_age(0.)
			var gap: float = g.lineup.pitcher.hand_socket.global_position.distance_to(g.quick.pitch.samples[0])
			release_errors[g.quick.pitcher_row.name] = gap
			check(gap<.05,"left-handed release point "+str(gap))
		wait_verdict()
		if g.page=="pitch_result": confirm()
		if g.page=="change": confirm()
	check(g.page=="club_auto" and g.fixture.new_plate,"automatic return at PA boundary")

func fixture(turn: int) -> void:
	if turn==4:
		for i in 5: navigate("focused")
		navigate("year_play")
		check(g.page=="" and g.fixture.reason.begins_with("指定球员") and g.fixture.human,"critical mode pitcher takes over")
		await shot("critical")
		g.render_age(0.)
		var gap: float = g.lineup.pitcher.hand_socket.global_position.distance_to(g.quick.origin)
		release_errors[g.quick.pitcher_row.name] = gap
		check(gap<.05,"right-handed release point")
		key(KEY_ESCAPE)
		navigate("quit")
		navigate("yes")
		check(g.page=="title","leave to pregame")
		g.year = g.save_year.restore()
		navigate("club")
		check(g.page=="club_before" and g.year.d.games.is_empty(),"reload before fixture")
		navigate("scheme")
		await shot("before")
	navigate("year_play")
	check(g.page=="club_auto","simulation begins")
	if turn==4:
		g.set_process(true)
		for i in 120:
			await get_tree().process_frame
			if g.quick.match_state.version>=2: break
		g.set_process(false)
		check(g.quick.match_state.version>=2,"normal frame processing advances automatic game")
		key(KEY_ESCAPE)
		var version: int = g.quick.match_state.version
		tick(30)
		check(g.page=="club_break" and g.quick.match_state.version==version,"freeze automatic game")
		navigate("return_auto")
		await shot("auto")
		await take_plate()
	for i in 8000:
		if g.page!="club_auto": break
		g._tick_auto(.2)
		if i%35==0: await get_tree().process_frame
	check(g.page=="club_report","completed match "+str(turn))
	if g.page!="club_report": return
	var log: Dictionary = g.year.d.games.back()
	stats.append([turn,log.score,log.lines.size(),log.total])
	check(log.lines.size()>=(9 if g.year.official(turn) else 3),"scheduled innings")
	navigate("collect")
	if turn==4:
		navigate("stats")
		check(g.page=="history","game record")
		await shot("history")
		key(KEY_ESCAPE)
		navigate("watch")
		check(g.page=="replay","turning point replay")
		tick(13)
		await shot("replay")
		key(KEY_ESCAPE)
		check(g.page=="club_report","return to report")
	if turn==7: await shot("report")
	navigate("next_turn")

func school() -> void:
	await entry()
	for t in range(2,25):
		check(g.year.d.turn==t and g.page=="club_home","calendar "+str(t))
		if g.page!="club_home": break
		if t==5:
			navigate("players")
			navigate("person_13")
			await shot("record")
			navigate("back")
		if t==6: await shot("scout")
		if t==10 and g.year.d.defeat:
			navigate("meeting")
			await shot("review")
			navigate("back")
		if t==15:
			await shot("autumn")
			navigate("hand")
			navigate("person_13")
			await shot("handover")
			navigate("back")
			navigate("sign")
			navigate("person_32")
			navigate("admit")
		if t==20:
			navigate("meeting")
			await shot("meeting")
			navigate("try_drill")
			check(g.year.d.training[0].type==5 and g.year.d.training[0].ids.size()>0,"winter practice")
		if t==23:
			g.year = g.save_year.restore()
			navigate("calendar")
			await shot("calendar")
			navigate("record_0")
			check(g.quick==null and g.fixture==null,"no active game required")
			navigate("watch")
			check(g.page=="replay","review saved clip from earlier game")
			tick(20)
			await shot("saved")
			check(g.board_rows[0].text.begins_with("白岬"),"archived scoreboard")
			navigate("touch")
			await shot("saved_field")
			key(KEY_ESCAPE)
			check(g.page=="club_report","return to earlier scores")
			key(KEY_ESCAPE)
			key(KEY_ESCAPE)
		navigate("end_turn")
		confirm()
		if g.page=="club_before": await fixture(t)
		if errors.size()>5: break
	check(g.page=="club_closed" and g.year.d.archives.size()==5,"graduate five players")
	if g.page!="club_closed": return
	await shot("closed")
	navigate("album")
	await shot("album")
	for info in g.year.d.archives:
		if info.clips.size():
			navigate("person_"+str(info.id))
			check(g.page=="replay","alumnus replay")
			navigate("contact")
			await shot("memory")
			key(KEY_ESCAPE)
			break
	key(KEY_ESCAPE)
	navigate("start_over")
	confirm()
	check(g.page=="club_closed" and g.save_year.restore().d.archives==g.year.d.archives,"closed restored / replace cancelled")

func run(root,_soak: bool) -> void:
	g = root
	g.new_source = 2436
	g.set_physics_process(false)
	g.set_process(false)
	await get_tree().process_frame
	await school()
	g.ambient.wind.stop()
	g.ambient.cheer.stop()
	g.ambient.voice.stop()
	await get_tree().create_timer(.5).timeout
	var result := JSON.stringify({"checks":checks,"frames":captured.size(),"errors":errors,
		"matches":stats,"release_gap_m":release_errors,"gpu":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info().string})
	var f := FileAccess.open(ROOT+"runtime.json",FileAccess.WRITE)
	f.store_line(result)
	f.close()
	print("P6A_RUNTIME ",result)
	get_tree().quit(0 if errors.is_empty() else 1)
