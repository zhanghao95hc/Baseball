## F6/T14. Keyboard, mouse and controller events through the main viewport.
## Only the clock is accelerated. Winners are decided by the match umpire.
extends "res://tests/p6a_runtime.gd"
const OUT := "res://.p6d-captures/"
var proof := {}
var baseline := ""
var supplied := ""

func shot(label: String) -> void:
	paint()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img.save_jpg(OUT+label+".jpg",.94)==OK,label)
	for id in g.items():
		check(id in g.ui.hits,"missing "+id+" on "+g.page)
		if id in g.ui.hits: check(Rect2(80,40,1760,1000).encloses(g.ui.hits[id]),"outside "+id)
	captured[label] = true
	print("P6D_FRAME ",label," ",g.page)

func _round() -> void:
	if g.tour.d.mode!=2: navigate("scheme")
	var n: int = g.tour.d.turn
	var team = g.tour
	var start: int = team.d.order[team.d.roles.find("P")]
	navigate("tour_start")
	if g.page!="club_auto":
		check(false,"could not start on "+g.page)
		return
	var state = g.fixture.match_state
	check(state.innings==3 and state.elimination and is_equal_approx(state.stamina[1],team.d.energy[start]),"opening rules, pitcher energy")
	var was_extra := false
	for i in 30000:
		if g.page!="club_auto": break
		if state.inning==4 and not was_extra:
			was_extra = true
			check(state.side==0 and state.outs==0 and state.bases[1]==state.order[0][posmod(state.cursor[0]-1,9)],"extra runner")
			if not captured.has("extra"): await shot("extra")
		g._tick_auto(.2)
		if i%27==0: await get_tree().process_frame
	if g.page not in ["tour_reward","tour_result"]:
		check(false,"result "+g.page)
		return
	var result: Dictionary = team.d.games.back()
	check(result.score[0]!=result.score[1] and state.finished,"no tied elimination")
	stats.append([team.d.seed,n,result.rival,result.score,result.lines.size(),result.total,start])
	check(g.tour_file.restore().d==team.d,"receipt persisted")
	check(FileAccess.get_sha256(g.save_year.path)==baseline,"school unchanged after game")
	print("P6D_GAME ",stats.back())

func _begin_loss() -> void:
	g.tour_seed = 214
	await shot("title")
	click("tour")
	await shot("captains")
	click("captain_14")
	if g.page!="tour_ready": check(false,"draft failed "+g.page); return
	await shot("first")
	navigate("arrange")
	await shot("line")
	navigate("apply_line")
	# Briefly enter a manual game and leave via the normal pause dialog.
	navigate("scheme")
	navigate("scheme")
	navigate("tour_start")
	check(g.page=="" and g.fixture.human,"manual game")
	await shot("field")
	key(KEY_L)
	await shot("switch")
	navigate("back")
	key(KEY_ESCAPE)
	navigate("quit")
	navigate("yes")
	check(g.page=="title","quit to title")
	navigate("tour")
	check(g.tour.d.turn==1 and g.tour.d.games.is_empty(),"pregame checkpoint")
	navigate("scheme")
	navigate("scheme")
	await _round()
	if errors.size(): return
	check(g.tour.d.offers==["bat","relief","legs"],"seed 214 offers")
	await shot("reward")

func _lose() -> void:
	var offers: Array = g.tour.d.offers.duplicate()
	var energy: Dictionary = g.tour.d.energy.duplicate()
	navigate("tour_exit")
	navigate("tour")
	check(g.tour.d.energy==energy and g.tour.d.offers==offers,"load before reward")
	navigate("prize_0")
	var who: int = g.award_target
	var base: int = g.tour.player(who).contact
	await shot("coach")
	navigate("tour_claim")
	navigate("tour_exit")
	navigate("tour")
	check(g.tour.d.turn==2 and g.tour.d.claims.size()==1 and g.tour.player(who).contact==base+6,"reward received once")
	check(not g.tour.claim(1,"bat",who),"duplicate blocked")
	joy = true
	navigate("route_1")
	check(g.tour_file.restore().d.pick==1,"switch opponent")
	navigate("route_0")
	joy = false
	await shot("fork")
	await _round()
	if errors.size(): return
	check(g.page=="tour_result" and g.tour.history.back().wins==1,"round lost")
	if errors.size(): return
	await shot("loss")
	proof["t14"] = {"offers":offers,"player":who,"before":base,"after":g.tour.player(who).contact}
	navigate("tour_next")
	navigate("captain_14")
	check(g.tour.d.claims.is_empty() and g.tour.player(who).contact==base and g.tour.history.size()==1,"new round clean")
	proof.t14["reset"] = g.tour.player(who).contact
	await shot("fresh")
	navigate("tour_exit")

func _video() -> void:
	g.tour_file.path = OUT+"film-%d.json"%Time.get_ticks_usec()
	g.tour_seed = 108
	navigate("tour")
	navigate("captain_19")
	await _round()
	if g.page!="tour_reward": check(false,"missing film opportunity"); return
	var option: int = g.tour.d.offers.find("video")
	navigate("prize_"+str(option))
	navigate("tour_claim")
	check(g.tour.d.video.size()==2,"preview both schools")
	await shot("video")
	navigate("route_1")
	var forecast: Dictionary = g.tour.d.video.duplicate(true)
	navigate("tour_exit")
	navigate("tour")
	check(g.tour.d.pick==1 and g.tour.d.video==forecast,"video retained on other opponent")
	await shot("video_alt")
	navigate("tour_exit")

func _win() -> void:
	# A separate test slot for a second route. All five matches play out.
	g.tour_file.path = OUT+"win-%d.json"%Time.get_ticks_usec()
	g.tour_seed = 201
	navigate("tour")
	navigate("captain_19")
	for stage in range(1,6):
		if g.page!="tour_ready": check(false,"unexpected "+g.page); return
		if stage==4:
			await shot("semi")
			navigate("route_0")
		if stage==5:
			navigate("arrange")
			navigate("starter_8")
			navigate("bench_20")
			navigate("apply_line")
			await shot("final")
		await _round()
		if errors.size(): return
		if stage==5: break
		if g.page!="tour_reward": check(false,"lost at "+str(stage)); return
		var offers: Array = g.tour.d.offers.duplicate()
		var key_name: String = "bat" if "bat" in offers else offers.front()
		navigate("prize_"+str(offers.find(key_name)))
		if stage==1: await shot("relief")
		navigate("tour_claim")
	check(g.page=="tour_result" and g.tour.history.back().wins==5 and g.tour.d.claims.size()==4,"five wins, no fifth reward")
	await shot("crown")
	navigate("tour_book")
	await shot("book")
	navigate("tour_close")
	navigate("tour_back")
	navigate("tour")
	check(g.page=="tour_result" and g.tour.history.size()==1,"result read once")
	navigate("tour_back")

func _exercise() -> void:
	navigate("skip")
	navigate("club")
	navigate("admit")
	navigate("leave_club")
	baseline = FileAccess.get_sha256(g.save_year.path)
	check(baseline!="","isolated school checkpoint")
	if supplied!="":
		g.tour_file.path = OUT+"restart-"+supplied+".json"
	if "--p6d-read" in OS.get_cmdline_user_args():
		navigate("tour")
		check(g.page=="tour_reward" and g.tour.d.offers==["bat","relief","legs"],"reopened process restores offers")
	else: await _begin_loss()
	if errors.size(): return
	proof["prize_page"] = {"offers":g.tour.d.offers.duplicate(),"energy":g.tour.d.energy.duplicate(),"seed":g.tour.d.seed}
	if "--p6d-write" in OS.get_cmdline_user_args(): return
	await _lose()
	if errors.size() or supplied!="": return
	await _video()
	if errors.size(): return
	await _win()
	if errors.size(): return
	navigate("club")
	check(g.page=="club_home" and g.year.d==g.save_year.restore().d and FileAccess.get_sha256(g.save_year.path)==baseline,"career retained")
	proof["career_unchanged"] = true

func run(root,_soak: bool) -> void:
	g = root
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sample=") and arg.get_slice("=",1).is_valid_int(): supplied = arg.get_slice("=",1)
	g.new_source = 2440
	g.set_physics_process(false)
	g.set_process(false)
	await get_tree().process_frame
	await _exercise()
	for channel in [g.ambient.wind,g.ambient.cheer,g.ambient.voice]: channel.stop()
	await get_tree().create_timer(.45).timeout
	var result := JSON.stringify({"checks":checks,"errors":errors,"frames":captured.size(),"games":stats,"proof":proof,
		"engine":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name()})
	var report := "runtime" if supplied=="" else "restart" if "--p6d-read" in OS.get_cmdline_user_args() else "before_restart"
	var file := FileAccess.open(OUT+report+".json",FileAccess.WRITE)
	file.store_line(result)
	file.close()
	print("P6D_RUNTIME ",result)
	get_tree().quit(0 if errors.is_empty() else 1)
