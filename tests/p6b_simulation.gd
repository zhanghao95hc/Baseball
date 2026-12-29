## T12 and T13. These fixed receipts isolate persistence and progression.
## tests/p6b_runtime.gd plays all nine games pitch by pitch.
extends SceneTree
const Year = preload("res://career/year.gd")
const Save = preload("res://career/year_save.gd")
const ROOT := "res://.p6b-captures/"
var errors := []
var checks := 0
var capture := {}
var prefix := ""

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		errors.append(label)
		push_error(label)

func fresh() -> Year:
	var y := Year.new()
	y.start(2440)
	return y

func receipt(y: Year, win: bool) -> Dictionary:
	var d := y.d
	var lineup := {}
	for i in 9: lineup[d.order[i]] = d.roles[i]
	var n := 9 if y.official(d.turn) else 3
	var score := [int(not win),int(win)]
	var lines := []
	for i in n: lines.append([0,0])
	lines[-1] = score.duplicate()
	var moment := {"game":y.season_id(),"pitch":41,"inning":n,"batter":y.player(d.order[1]).name,"pitcher":"对手",
		"call":"fair","involved":d.order.duplicate(),"runs":1}
	var teams := []
	for i in 2: teams.append({"R":score[i],"H":score[i],"BB":0,"K":2})
	return {"id":y.season_id(),"finished":true,"winner":int(win),"score":score,"first_side":int(win),"walkoff":win,
		"walkoff_batter":moment.batter,"hits":score[1],"strikeouts":2,"teams":teams,"total":41,
		"lines":lines,"people":{},"appearances":lineup,"changes":[],"moment":moment}

func commit_turn(y: Year, win := false) -> void:
	check(y.train_and_advance()=="","plan "+str(y.day()))
	if y.d.phase!="play": return
	var row := receipt(y,win)
	check(y.accept_game(row) and not y.accept_game(row),"submit exactly once")
	check(y.advance_report() and not y.advance_report(),"close exactly once")

func three_years(recruit: bool) -> Year:
	var y := fresh()
	var file := Save.new(prefix+("full" if recruit else "bare")+".json")
	var ids := []
	var previous := []
	var depth := []
	var years := []
	var games := []
	for n in range(1,4):
		var d := y.d
		check(d.year==n and d.turn==1 and d.phase=="spring","new spring")
		check(d.pool.size()==8 and d.picked.is_empty() and d.seen.is_empty(),"eight unique candidates")
		for uid in d.pool:
			check(uid not in ids and uid not in previous,"ID never recycled")
			ids.append(uid)
		if recruit:
			for uid in d.pool.slice(0,6):
				if d.members.size()+d.picked.size()<24: check(y.pick(uid)=="","sign to cap")
		y.finish_recruit()
		for t in range(1,25):
			var tag := "year %d turn %d"%[n,t]
			check(y.day()==24*(n-1)+t and y.issues()=="","T12 legal "+tag)
			check(y.valid_line(d.order,d.roles,y.eligible())=="" and d.members.size() in range(9,25),"T12 lineup "+tag)
			for uid in d.members: check(uid not in previous,"alumni frozen")
			if recruit and t==16:
				d.phase = "autumn"
				for uid in d.pool:
					if d.members.size()+d.picked.size()<24: y.pick(uid)
				y.finish_recruit()
			if t==15:
				depth.append(d.members.size())
				if n==1: check(y.transfer(13,11,3),"mentor selected")
			check(y.train_and_advance()=="",tag)
			if d.phase=="play":
				var g := receipt(y,recruit)
				check(g.id not in games and y.accept_game(g),"unique competition")
				games.append(g.id)
				check(file.store(y),"write report")
				var restored := file.restore()
				if not restored:
					check(false,"restore "+tag)
					return y
				check(restored.d==d and not restored.accept_game(g),"T13 persisted result is final")
				check(restored.advance_report() and not restored.advance_report(),"T13 no double end")
				y = restored
				d = y.d
			check(file.store(y),tag+" atomic store")
			var reread := file.restore()
			if reread: check(reread.d==d,tag+" full roundtrip")
			else: check(false,tag+" no snapshot")
		check(d.phase=="closed" and d.archives.size()==d.seniors.size(),"one graduation")
		check(y.train_and_advance()!="" and not y.advance_report(),"no second graduation")
		if not recruit: check(d.defeat==7 and d.games.size()==3,"no unexpected knockout")
		else: check(d.national==4 and d.school_history.size()==n,"championship by year")
		previous.append_array(d.seniors)
		years.append(d.archives.size())
		var again := file.restore()
		check(again!=null and again.d==d,"T13 repeated read after graduation")
		if n<3:
			var alumni: Array = d.archives.duplicate(true)
			check(y.next_year() and not y.next_year(),"new season once")
			check(y.d.history.back().archives==alumni and y.d.archives.is_empty(),"archive detached")
			check(y.d.games.is_empty() and y.d.goal==0 and y.d.defeat==0,"season goals and losses reset")
		else:
			check(not y.next_year() and y.day()==72 and y.d.history.size()==2,"three-year cap")
			check(d.bonus.is_empty(),"no fictitious year four")
			check(y.memorials().size()==3,"ending exists")
			if recruit: check(y.memorials()[0].game==d.games.back().id,"latest walkoff")
			else:
				check(y.d.fills.size()==9 and depth==[11,9,9],"T12 automatic intake")
				check(y.memorials()[0].title=="第一分","first run fallback")
				for fill in y.d.fills:
					var p := y.player(fill.uid)
					check(p.contact==40 and (p.main!="P" or (p.vmax==120 and p.pitches==[0,2])),"emergency baseline")
	capture["champion" if recruit else "T12"] = {"games":games.size(),"days":y.day(),"graduations":years,"autumn_members":depth,"fills":y.d.fills.size()}
	return y

func rotation_overlap() -> void:
	# A pitcher in the rotation can already be starting as an outfielder.
	var y := fresh()
	y.finish_recruit()
	var rf: int = y.d.roles.find("RF")
	var mound: int = y.d.roles.find("P")
	y.d.order[rf] = 20
	var before: Array = y.d.order.duplicate()
	var file := Save.new(prefix+"rotation.json")
	y.set_starter(20)
	check(y.d.order==before and y.d.roles[rf]=="P" and y.d.roles[mound]=="RF","rotation preserves lineup and swaps defense")
	check(y.issues()=="" and file.store(y),"two-way lineup saves")
	var read := file.restore()
	if not read:
		check(false,"rotation checkpoint")
		return
	read.set_starter(19)
	check(read.d.order==before and read.d.roles[rf]=="RF" and read.d.roles[mound]=="P","rotation returns to first pitcher")
	check(read.issues()=="" and file.store(read) and file.restore().d==read.d,"save after rotation restored")

func training_and_mail() -> void:
	var y := fresh()
	y.finish_recruit()
	for i in 3:
		for uid in [11,13]: y.toggle_training(0,uid)
		commit_turn(y)
	check(y.d.pairs["11/13"]==3 and y.d.events.size()==1,"relationship 3")
	y.mark_read(0)
	var index: Dictionary = y.d.read_index.duplicate()
	while y.d.turn<15: commit_turn(y)
	check(y.transfer(13,11,3),"pass notebook")
	while y.d.phase=="plan": commit_turn(y)
	var save := Save.new(prefix+"bonus.json")
	check(save.store(y),"save gift pending")
	y = save.restore()
	check(y.next_year() and y.d.bonus[11].from==13,"gift across graduation")
	y.finish_recruit()
	commit_turn(y)
	check(y.d.bonus.has(11),"rest does not consume")
	for i in 2:
		y.plan_type(i,3)
		y.toggle_training(i,11)
	var initial: int = y.player(11).xp.field
	check(y.preview(11).xp.field==initial+30 and y.preview(11).xp.field==initial+30 and y.d.bonus.has(11),"two preview calls, just one bonus")
	check(save.store(y),"save before gift")
	var replay := save.restore()
	commit_turn(y)
	commit_turn(replay)
	check(replay.d==y.d and y.player(11).xp.field==initial+30 and not y.d.bonus.has(11),"T13 replay prior turn, gift only once")
	check(save.store(y) and save.restore().d==save.restore().d,"T13 restore twice")
	check(y.memorials()[1].ids==[13,11] and y.d.first_pair==[11,13],"first recipient")
	var fresh_run := Year.new()
	fresh_run.start(192,index)
	check(fresh_run.d.read_index==index and fresh_run.d.pairs.is_empty() and fresh_run.d.bonus.is_empty() and fresh_run.d.history.is_empty(),"new game inherits no progress")
	var pairs := fresh()
	pairs.finish_recruit()
	for i in 6: pairs.bond([11,12],1,{})
	check(pairs.promise(1,0) and not pairs.promise(1,1),"one goal")
	for i in 10: pairs.bond([11,12],1,{})
	check(pairs.d.targets["11/12"].done and pairs.d.pairs["11/12"]==10,"goal and relationship cap")
	check(pairs.d.events.size()==3 and pairs.photo_friends(11)==[12],"one photo, one event per tier")
	pairs.post("test",0,[11],"优先","毕业","毕业短笺",1)
	check(pairs.long_story(0) and not pairs.long_story(1),"one scene per turn")
	commit_turn(pairs)
	check(not pairs.long_story(0),"deadline fallback")
	check(pairs.memorials()[1].title=="同一组的两个人" and pairs.memorials()[2].title=="全队合照","fallback memoirs")
	capture.gift = {"base":initial,"after":y.player(11).xp.field,"left":y.d.bonus.size()}

func write_text(path: String, value: String) -> void:
	var stream := FileAccess.open(path,FileAccess.WRITE)
	stream.store_string(value)
	stream.close()

func legacy(data: Dictionary) -> String:
	var copy := data.duplicate(true)
	for key in ["year","origin_seed","history","events","read_index","targets","first_run","last_walkoff","first_pair","first_gift","photos","fills"]:
		copy.erase(key)
	for game in copy.games: game.erase("year")
	for p in copy.players.values():
		for row in p.log: row.erase("year")
	for page in copy.archives: page.last.erase("year")
	var raw := Marshalls.variant_to_base64(copy,false)
	return JSON.stringify({"mode":"qingxi-year","version":1,"content":"P6a-1","last":copy.serial,
		"saved":"2026-12-29","payload":raw,"check":raw.sha256_text()})

func persistence() -> void:
	var y := fresh()
	var file := Save.new(prefix+"auto.json")
	check(file.store(y),"first store")
	var original := FileAccess.get_file_as_string(file.path)
	y.finish_recruit()
	commit_turn(y)
	for i in range(1,4):
		var slot = file.manual(i)
		check(slot.store(y),"slot "+str(i))
		commit_turn(y)
	check(file.restore().d.phase=="spring","auto separate")
	for i in range(1,4):
		check(file.manual(i).restore().d.turn==i+1,"three independent saves")
	check(file.store(y),"rolling store")
	write_text(file.path+".new","interrupted")
	check(file.restore().d==y.d,"partial temporary ignored")
	write_text(file.path,"partial")
	var backup := file.restore()
	check(backup!=null and backup.d.phase=="spring" and file.warning!="","previous checkpoint recovered")
	check(file.store(backup) and FileAccess.get_file_as_string(file.path+".bak")==original,"preserve healthy backup")
	var future := JSON.stringify({"mode":"qingxi-year","version":999})
	write_text(file.path,future)
	check(file.restore()==null and file.protected and not file.store(y) and FileAccess.get_file_as_string(file.path)==future,"future version never replaced")
	write_text(file.path,"broken")
	write_text(file.path+".bak","broken backup")
	check(file.restore()==null and file.protected and not file.store(y) and FileAccess.get_file_as_string(file.path)=="broken","both corrupt protected")
	while y.d.phase=="plan":
		if y.d.turn==15: check(y.transfer(13,11,3),"legacy recipient")
		commit_turn(y)
	var old := Save.new(prefix+"legacy.json")
	var source := legacy(y.d)
	var early := y.d.duplicate(true)
	early.erase("shared")
	for row in early.games: row.moment.erase("game")
	var earliest = early.games.front()
	early.yearbook.append(earliest.id)
	early.archives.front().clips.append(earliest.moment.duplicate(true))
	write_text(old.path,legacy(early))
	var rescued := old.restore()
	check(rescued!=null and rescued.d.shared.is_empty() and rescued.d.archives.front().clips.front().game==earliest.id,"text-only P6a records")
	write_text(old.path,source)
	var past := old.restore()
	check(past!=null and old.migrated and FileAccess.get_file_as_string(old.path)==source,"upgrade in memory only")
	if not past: return
	check(past.d.year==1 and past.d.archives==y.d.archives and past.d.bonus==y.d.bonus,"P6a roster and inheritance")
	check(past.next_year() and old.store(past),"upgrade store year 2")
	check(old.restore().d==past.d and not old.migrated and FileAccess.get_file_as_string(old.path+".v1")==source,"original legacy copy retained")
	var invalid := past.d.duplicate(true)
	invalid.members[1] = invalid.members[0]
	check(not old.valid(invalid),"duplicate member")
	invalid = past.d.duplicate(true)
	invalid.history[0].games[0].appearances[987654] = "P"
	check(not old.valid(invalid),"orphan appearance")
	invalid = past.d.duplicate(true)
	invalid.history[0].schedule[7] = "unknown"
	check(not old.valid(invalid),"invalid draw")
	invalid = past.d.duplicate(true)
	invalid.history[0].archives[0].id = 999
	check(not old.valid(invalid),"orphan alumni record")
	invalid = past.d.duplicate(true)
	invalid.photos["13/999"] = [13,999]
	check(not old.valid(invalid),"orphan portrait")
	invalid = past.d.duplicate(true)
	invalid.first_gift.to = 999
	check(not old.valid(invalid),"orphan gift")
	check(past.d.events.is_empty(),"no invented P6a scenes")
	invalid = y.d.duplicate(true)
	invalid.events[0].players.append(999)
	check(not old.valid(invalid),"orphan note")
	var later := JSON.stringify({"mode":"qingxi-year","version":Save.VERSION,"content":"next"})
	write_text(old.path,later)
	check(old.restore()==null and old.protected and not old.store(past) and FileAccess.get_file_as_string(old.path)==later,"protect unknown content revision")
	capture.T13 = {"slots":3,"previous":"P6a-1","current":Save.CONTENT,"upgraded_year":past.d.year,"protected":file.protected}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	prefix = ROOT+"trial-%d-"%Time.get_ticks_usec()
	three_years(false)
	three_years(true)
	rotation_overlap()
	training_and_mail()
	persistence()
	capture.checks = checks
	capture.errors = errors
	write_text(ROOT+"simulation.json",JSON.stringify(capture,"  "))
	print("P6B_TEST ",JSON.stringify(capture))
	quit(int(not errors.is_empty()))
