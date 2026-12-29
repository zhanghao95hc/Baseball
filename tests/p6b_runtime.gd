## T12, T13 through the actual window. No game outcome injection.
extends "res://tests/p6a_runtime.gd"
const OUT := "res://.p6b-captures/"
var retired := []
var days := []

func shot(label_text: String) -> void:
	paint()
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	check(image.save_jpg(OUT+label_text+".jpg",.94)==OK,label_text)
	for id in g.items():
		check(id in g.ui.hits,"no control "+id+" on "+g.page)
	captured[label_text] = true
	print("P6B_FRAME ",label_text," ",g.page)

func _match_day(n: int, t: int) -> void:
	if g.year.d.mode!=2: navigate("scheme")
	navigate("year_play")
	check(g.page=="club_auto","automatic fixture")
	for i in 12000:
		if g.page!="club_auto": break
		g._tick_auto(.2)
		if i%32==0: await get_tree().process_frame
	check(g.page=="club_report","actual game completed")
	if g.page!="club_report": return
	var result: Dictionary = g.year.d.games.back()
	stats.append([n,t,result.score,result.lines.size(),result.total])
	if t==7:
		check(result.winner==0 and result.lines.size()>=9,"first round loss "+str(n))
		navigate("collect")
		if n==1:
			navigate("files")
			navigate("slot2")
			navigate("file_mode")
			navigate("slot2")
			await shot("confirm_load")
			navigate("ok")
			check(g.page=="club_report" and g.fixture==null and g.year.d.games.size()==2 and g.year.player(19).xp.control==4,"restore report once")
			navigate("watch")
			await shot("restored")
			key(KEY_ESCAPE)
	navigate("next_turn")

func _letter() -> void:
	navigate("mail")
	await shot("mail")
	check(g.note().code=="battery","real first-round loss, both battery players")
	if g.note().code=="battery":
		navigate("pitch_log")
		await shot("pitch_log")
		key(KEY_ESCAPE)
		var before: Dictionary = g.year.d.duplicate(true)
		navigate("bullpen")
		check(g.page=="" and g.quick.exercise,"practice from story")
		if g.page=="":
			await shot("exercise")
			confirm()
			wait_verdict()
			check(g.page=="practice_result","finish practice")
			navigate("end_drill")
		check(g.page=="club_mail" and before==g.year.d,"practice leaves season untouched")
	key(KEY_ESCAPE)

func _train(n: int,t: int) -> void:
	if n==2 and t==1:
		navigate("train_team")
		for i in 3: navigate("course_type")
		navigate("person_11")
		await shot("carry")
		navigate("back")
	elif (n==2 and t in [9,10]) or (n==3 and t==8):
		navigate("train_team")
		navigate("person_11")
		navigate("person_12")
		navigate("back")

func _career() -> void:
	navigate("skip")
	navigate("club")
	for n in range(1,4):
		check(g.year.d.year==n and g.page=="club_recruit","April "+str(n))
		if g.page!="club_recruit": return
		if n==2: await shot("newcomers")
		navigate("admit")
		if n==1:
			await shot("home")
			click("files")
			await shot("empty")
			navigate("slot1")
			navigate("slot1")
			await shot("overwrite")
			key(KEY_ESCAPE)
			key(KEY_ESCAPE)
		for t in range(1,25):
			if g.page!="club_home":
				check(false,"stuck on "+g.page)
				return
			check(g.year.d.turn==t and g.year.d.year==n,"no missing turn")
			days.append(g.year.day())
			await _train(n,t)
			if n==1 and t==8: await _letter()
			if n==1 and t==15:
				navigate("hand")
				navigate("person_13")
				check(g.year.d.partners[13].to==11,"gift to Kazama")
				navigate("back")
			if n>=2 and t==15:
				check(g.year.d.members.size()==9 and g.year.issues()=="","automatic rescue")
				await shot("rescued"+str(n))
			if n==2 and t==11:
				navigate("mail")
				await shot("promise")
				check("plan_together" in g.items(),"relationship 6")
				if "plan_together" in g.items(): navigate("plan_together")
				click("letter_1")
				check(g.note_index==1,"select letter by mouse")
				key(KEY_ESCAPE)
			navigate("end_turn")
			confirm()
			if n==2 and t==1:
				check(not g.year.d.bonus.has(11) and g.year.player(11).xp.field==20,"gift applied once")
			if g.page=="club_before": await _match_day(n,t)
			if errors.size()>4: return
		check(g.page=="club_closed" and g.year.d.defeat==7,"graduation "+str(n))
		if g.page!="club_closed": return
		retired.append(g.year.d.seniors.duplicate())
		await shot("graduation"+str(n))
		if n<3:
			navigate("files")
			if n==1: navigate("slot3")
			await shot("slots"+str(n))
			navigate("back")
			if n==1:
				navigate("album")
				navigate("person_24")
				check(g.chosen==24 and g.ui._rain_photo(24),"bench without a plate appearance")
				await shot("shelter")
				key(KEY_ESCAPE)
			navigate("next_year")
		else:
			check("next_year" not in g.items() and days==range(1,73),"ends after 72")
			navigate("album")
			await shot("album")
			check("photos" in g.items(),"photo unlocked")
			if "photos" in g.items():
				key(KEY_RIGHT)
				navigate("photos")
				check(g.page=="club_photo","open photo for selected graduate")
				await shot("photo")
				key(KEY_ESCAPE)
			key(KEY_ESCAPE)
			navigate("memories")
			for idx in 3:
				await shot("page"+str(idx))
				navigate("flip")
			joy = true
			navigate("annals")
			navigate("year_step")
			await shot("history")
			click("summer_2")
			check(g.viewed_year==2,"select year by mouse")
			click("summer_1")
			joy = true
			navigate("past_player")
			await shot("alumnus")
			key(KEY_ESCAPE,JOY_BUTTON_B)
			navigate("past_game")
			await shot("old_game")
			key(KEY_ESCAPE,JOY_BUTTON_B)
			key(KEY_ESCAPE,JOY_BUTTON_B)
			key(KEY_ESCAPE,JOY_BUTTON_B)
			joy = false
			check(g.page=="club_closed","back from annals")
			var closed: Dictionary = g.year.d.duplicate(true)
			navigate("leave_club")
			g.year = g.save_year.restore()
			navigate("club")
			check(g.year.d==closed and g.page=="club_closed","reopen finished career")
			navigate("start_over")
			navigate("ok")
			check(g.page=="club_recruit" and g.year.d.history.is_empty() and g.year.d.events.is_empty() and g.year.d.read_index==closed.read_index,"only read index retained")
			navigate("files")
			navigate("file_mode")
			navigate("slot3")
			navigate("ok")
			check(g.page=="club_closed" and g.year.d.year==1 and g.year.d.games.size()==3,"manual slot survives new career")

func run(root,_soak: bool) -> void:
	g = root
	g.new_source = 2440
	g.set_physics_process(false)
	g.set_process(false)
	await get_tree().process_frame
	await _career()
	for channel in [g.ambient.wind,g.ambient.cheer,g.ambient.voice]: channel.stop()
	await get_tree().create_timer(.5).timeout
	var result := JSON.stringify({"checks":checks,"errors":errors,"frames":captured.size(),"days":days.size(),"seed":2440,
		"games":stats,"retired":retired,"engine":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name()})
	var f := FileAccess.open(OUT+"runtime.json",FileAccess.WRITE)
	f.store_line(result)
	f.close()
	print("P6B_RUNTIME ",result)
	get_tree().quit(0 if errors.is_empty() else 1)
