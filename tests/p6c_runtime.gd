## Real season, followed by four separate scripted display samples.
extends "res://tests/p6a_runtime.gd"
const Cases = preload("res://tests/p6c_cases.gd")
const OUT := "res://.p6c-captures/"
var proof := {}
var signals := []
var ended := 0

func shot(title: String) -> void:
	g.banner_left = 0
	paint()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img.save_jpg(OUT+title+".jpg",.94)==OK,title)
	for id in g.items():
		check(id in g.ui.hits,"no control "+id+" on "+g.page)
		if id in g.ui.hits: check(Rect2(80,42,1760,1000).encloses(g.ui.hits[id]),"outside viewport "+id)
	captured[title] = true
	print("P6C_FRAME ",title," ",g.page)

func _game() -> void:
	var preview: Dictionary = g.year.scout_report(g.year.d.turn)
	if g.year.d.mode!=2: navigate("scheme")
	navigate("year_play")
	if g.page!="club_auto":
		check(false,"start fixture")
		return
	var state = g.fixture.match_state
	for n in 9:
		var uid: int = state.order[0][n]
		check(preview.rows[n]==state.players[uid],"pitcher and all starters match preview")
	if g.year.d.year==2:
		check(preview.conserve and g.fixture.brains[1].conserve,"rematch conserves")
		check(g.fixture.talents.options(state,0).is_empty(),"no premature skill")
		check("ace" in g.fixture.talents.unlocked,"rematch skill")
	for i in 12000:
		if g.page!="club_auto": break
		var line: String = g.fixture.signal_text
		if line!="" and line not in signals:
			signals.append(line)
			await shot("request")
		g._tick_auto(.2)
		if i%32==0: await get_tree().process_frame
	if g.page!="club_report":
		check(false,"report reached")
		return
	var book: Dictionary = g.year.d.games.back()
	check(preview==book.opposition,"saved exact lineup")
	stats.append([book.year,book.turn,book.opponent,book.score,book.total])
	if book.year==1 and book.turn==4:
		check(book.facts.loaded>0 and book.facts.ace.spent,"actual loaded bases and fatigue")
		check(book.facts.baits.size()==2 and book.film.size()>0,"observations and bench film")
		proof["bases_loaded"] = book.facts.loaded
		proof["bait"] = book.facts.baits.map(func(dot): return dot.pitch)
		navigate("collect")
	if book.year==2: proof["rematch"] = book.facts.ace
	navigate("next_turn")

func _letters() -> void:
	navigate("stories")
	await shot("letters")
	for i in 6:
		if i:
			navigate("profile_step")
			await shot("letter"+str(i))
		var who: int = g.actor()
		check(g.year.chapters(who).size()>0,"entry "+str(who))
		if "reply_a" not in g.items(): check(false,"reply "+str(who)); return
		navigate("reply_a" if i%2==0 else "reply_b")
		check(g.year.answered(who),"answered")
		if who==19:
			await shot("answer")
			navigate("scene_step")
			check(g.story_entry().branch=="loaded","find request in same player's earlier notes")
			await shot("loaded")
		if who==13:
			navigate("pencil")
			await shot("notes")
			key(KEY_ESCAPE)
		if who==24:
			var before: Dictionary = g.year.d.duplicate(true)
			navigate("film")
			check(g.page=="replay" and g.tape.batter==24,"replay bench practice")
			if g.page=="replay":
				g._scrub(g.tape.pitch.contact_time-.06)
				await shot("film")
				g._scrub(g.tape.pitch.contact_time+.10)
				await shot("film_follow")
				key(KEY_ESCAPE)
			check(g.page=="club_people" and before==g.year.d,"training has no game effect")
	check(g.year.unlocked().size()==5,"five skills")
	key(KEY_ESCAPE)
	navigate("mail")
	navigate("detail")
	check(g.page=="club_people" and g.story_entry().id==g.note().id,"inbox and person point to same note")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	navigate("leave_club")
	g.year = g.save_year.restore()
	navigate("club")
	check(g.year.unlocked().size()==5 and g.year.d.turn==5,"persist replies")

func _career() -> void:
	navigate("skip")
	navigate("club")
	navigate("admit")
	await shot("home")
	click("scouting")
	await shot("industry")
	click("visitor_2")
	check(g.visitor_index==2,"select third hitter")
	navigate("school_step")
	await shot("regional")
	joy = true
	navigate("league")
	await shot("national")
	navigate("visitor_step")
	await shot("batter")
	key(KEY_ESCAPE,JOY_BUTTON_B)
	joy = false
	for turn in range(1,29):
		if g.page!="club_home" or errors.size()>2:
			check(false,"blocked before day "+str(turn))
			return
		if turn==5: await _letters()
		if turn==8:
			navigate("mail")
			await shot("loss")
			check(g.note().code=="battery" and g.note().text.contains("最后一球"),"defeat branch")
			key(KEY_ESCAPE)
		if turn==15:
			navigate("stories")
			navigate("profile_step")
			navigate("profile_step")
			navigate("pencil")
			navigate("open_mentor")
			check(g.page=="club_hand" and g.chosen==13,"choose from notebook")
			navigate("person_13")
			navigate("back")
		navigate("end_turn")
		confirm()
		if g.page=="club_before":
			if turn==28: await shot("rematch")
			await _game()
		ended = turn
		if turn==24:
			navigate("annals")
			navigate("honors")
			await shot("honors")
			key(KEY_ESCAPE)
			navigate("past_game")
			navigate("view_team")
			await shot("snapshot")
			check(g.frozen_lineup and g.dossier==g.year.d.games[0].opposition,"archived opponents")
			key(KEY_ESCAPE)
			key(KEY_ESCAPE)
			key(KEY_ESCAPE)
			navigate("stories")
			navigate("profile_step")
			navigate("profile_step")
			navigate("pencil")
			check(g.year.d.partners[13].to==11 and g.year.pencil_marks().size()==2,"original handwriting and recipient")
			await shot("inherit")
			key(KEY_ESCAPE)
			key(KEY_ESCAPE)
			navigate("next_year")
			navigate("admit")
	check(ended==28 and g.year.d.turn==5,"second spring completed")
	check(signals.size()>0,"heard request after loaded bases")
	check(g.save_year.restore().d==g.year.d,"disk matches career")

# Display synthetic outcomes separately after completing the uninterrupted
# playthrough. No sample is written to the auto or manual checkpoints.
func _outcome_views() -> void:
	var original = g.year
	var stored: Dictionary = g.save_year.restore().d
	g._title()
	g.year = Cases.season(true)
	g._open_year()
	navigate("annals")
	navigate("honors")
	await shot("sample_title")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	navigate("mail")
	var winner := Cases.locate(g.year,"battery")
	check(winner>=0,"championship conversation")
	for i in winner: navigate("mail_step")
	check(g.note().note.contains("不敢投") and not g.year.long_story(winner),"championship note below retirement")
	await shot("sample_crown")
	g._title()
	g.year = Cases.season(false,true)
	g._open_year()
	navigate("mail")
	check(g.note().code=="bullpen" and "bullpen" not in g.items(),"benched pitcher cannot practice nonexistent delivery")
	await shot("sample_bullpen")
	key(KEY_ESCAPE)
	navigate("stories")
	check(g.story_entry().note.contains("未出场"),"unused pitcher")
	await shot("sample_bench")
	g._title()
	g.year = original
	check(g.save_year.restore().d==stored,"dialogue samples leave real checkpoint untouched")

func run(root,_soak: bool) -> void:
	g = root
	g.new_source = 2440
	g.set_physics_process(false)
	g.set_process(false)
	await get_tree().process_frame
	await _career()
	if errors.is_empty(): await _outcome_views()
	for channel in [g.ambient.wind,g.ambient.cheer,g.ambient.voice]: channel.stop()
	await get_tree().create_timer(.5).timeout
	var result := JSON.stringify({"checks":checks,"errors":errors,"frames":captured.size(),"days":ended,"seed":2440,
		"games":stats,"facts":proof,"sample_views":4,"signals":signals,"engine":Engine.get_version_info().string,"gpu":RenderingServer.get_video_adapter_name()})
	var file := FileAccess.open(OUT+"runtime.json",FileAccess.WRITE)
	file.store_line(result)
	file.close()
	print("P6C_RUNTIME ",result)
	get_tree().quit(0 if errors.is_empty() else 1)
