## E3, E4, F4, H1 and H2. Factual predicates, sample results, real fixtures.
extends SceneTree
const Cases = preload("res://tests/p6c_cases.gd")
const Year = preload("res://career/year.gd")
const Save = preload("res://career/year_save.gd")
const Fixture = preload("res://career/fixture.gd")
const Scout = preload("res://career/rivals.gd")
const Facts = preload("res://career/story_facts.gd")
const CPU = preload("res://simulation/opponent.gd")
const Pitch = preload("res://simulation/pitch.gd")
const OUT := "res://.p6c-captures/"
var errors := []
var checks := 0
var summary := {}
var token := ""

func check(value: bool, label: String) -> void:
	checks+=1
	if not value:
		errors.append(label)
		push_error(label)

func _teams() -> void:
	check(Scout.problem()=="","content preflight")
	var unique := {}
	var total := 0
	for i in 22:
		var previous := {}
		for n in range(1,4):
			var y := Cases.start()
			y.d.year = n
			y.d.schedule[4] = Year.SCHOOLS[i]
			y.d.turn = 4
			var forecast := y.scout_report(4)
			var g := Fixture.new(Fixture.STANCE,1.2)
			g.open(y,{})
			var state := g.match_state
			check(state.validation_error()=="" and state.order[0]==forecast.order,"legal visitor order %d/%d"%[i,n])
			check(is_equal_approx(state.stamina[0],70.+.6*state.players[6].endurance),"correct endurance")
			check(forecast.key==state.players[6].key and forecast.pitches==state.players[6].pitches,"pitcher profile")
			var continuing := 0
			var players := {}
			for slot in 9:
				var p: Dictionary = forecast.rows[slot]
				check(state.players[state.order[0][slot]]==p,"starter agrees")
				check(p.grade in range(1,4) and p.main==p.position and p.sub.size()<=2,"role and grade")
				check((p.main=="P")==not p.pitches.is_empty(),"only pitchers pitch")
				if n==1 and i==0:
					var e2: Array = Scout.Roster.BATS[slot]
					check([p.contact,p.power,p.eye,p.speed,int(p.left)]==e2,"E2 unchanged")
				if p.key in previous:
					var old: Dictionary = previous[p.key]
					check(p.name==old.name and p.grade==old.grade+1 and old.grade<3,"retained identity")
					continuing+=1
				elif n>1: check(p.grade==1 and p.key not in unique,"new identity")
				players[p.key] = p
				unique[p.key] = true
				total+=1
			check(n==1 or continuing==6,"three retire each spring")
			previous = players
			state.players[6].pitches.clear()
			check(y.scout_report(4)==forecast,"no mutation back to catalog")
	check(unique.size()==330,"22 x 15 regional and national identities")
	check(Scout.report(0,2).pitcher=="黑崎" and Scout.report(0,3).pitcher!="黑崎","rival graduates")
	summary["lineups"] = {"regional":7,"national":15,"years":3,"starters_checked":total,"identities":unique.size()}

func _branches() -> void:
	var champion := Cases.season(true)
	var bench := Cases.season(false,true)
	var loss := Cases.season(false)
	var no_catcher := Cases.season(false,false,true)
	check(champion.d.school_history.size()==1 and champion.d.national==4,"title registered")
	check(champion.d.regional==3 and champion.d.wins==7 and champion.d.defeat==0,"seven wins")
	var prize: Dictionary = champion.d.events[Cases.locate(champion,"battery")]
	check(prize.text.contains("不敢投") and prize.note.contains("冠军旗") and not prize.text.contains("还想投"),"win dialogue")
	check(champion.d.events.filter(func(e):return e.code=="battery").size()==1,"no loss prompts after any earlier win")
	check(bench.d.events[0].code=="bullpen" and Cases.locate(bench,"battery")==-1,"unused pitcher")
	check(Cases.locate(no_catcher,"battery")==-1,"no catcher, no joint dialogue")
	check(loss.d.events[0].code=="battery" and loss.d.events[0].text.contains("最后一球"),"lost with both on field")
	check(bench.chapters(19).front().note.contains("未出场"),"no fictional appearance")
	for uid in [19,14,11,13,24]:
		check(champion.chapters(uid).any(func(e):return e.branch=="crown1") and not champion.chapters(uid).any(func(e):return e.branch=="out1"),"champion "+str(uid))
		check(loss.chapters(uid).any(func(e):return e.branch=="out1") and not loss.chapters(uid).any(func(e):return e.branch=="crown1"),"defeat "+str(uid))
	check(Cases.locate(loss,"story/24/bench")>=0,"bench fallback")
	var late: Dictionary = loss.chapters(11).back()
	while loss.d.turn<13: loss.train_and_advance()
	check(not loss.can_answer(late) and not loss.answer(11,late.id,1),"expired note")
	summary["sample_dialogue"] = {"loss":"battery","champion":"championship note","benched":"bullpen","absent_catcher":"no joint scene"}

func _observations() -> void:
	var b := {"batter":14,"pitcher":6,"side":1,"score":[2,0],"bases":[11,0,0]}
	var a := {"side":1,"bases":[14,11,0],"finished":false}
	var event := {"before":b,"after":a,"pitch":8,"action":"normal","call":"fair","scorers":[],"sac_fly":false,"kind":2,"location":Vector3(.38,.6,-.43)}
	check(Facts.advanced(event)==11,"advance while trailing")
	for action in ["power","bunt","take"]:
		event.action = action
		check(Facts.advanced(event)==0,"wrong bat "+action)
	event.action = "normal"
	b.score = [0,0]
	check(Facts.advanced(event)==0,"not behind")
	b.score = [1,0]
	a.bases = [0,0,0]
	check(Facts.advanced(event)==0,"removed runner not advanced")
	event.scorers = [11]
	check(Facts.advanced(event)==11,"run counts")
	var observe := Facts.new()
	observe.committed(event,null,false,true,false)
	check(observe.facts.baits.is_empty(),"ordinary miss is not bait")
	observe.committed(event,null,true,false,false)
	check(observe.facts.baits.is_empty(),"not observing")
	observe.committed(event,null,true,true,false)
	check(observe.facts.baits.size()==1,"visible chase pitch")
	var y := Cases.start()
	for i in 4: y.train_and_advance()
	var first := Cases.make(y,false)
	first.facts = observe.facts
	var tape := {"swing":{"hit":true},"events":[{"type":"control","actor":12},{"type":"control","actor":11}],
		"attempt":{"acrobat":11,"jumping":false,"failed":true}}
	b.side = 0
	b.batter = 1
	b.pitcher = 19
	event.pitch = 10
	observe.committed(event,tape,false,false,false)
	check(observe.facts.miss==10 and observe.facts.stop==0,"failed dive then relay")
	check(y.accept_game(first) and y.advance_report(),"spring evidence")
	check(Cases.locate(y,"story/13/signals")==-1 and Cases.locate(y,"story/11/letter")==-1,"one bait or failed attempt alone not enough")
	y.train_and_advance()
	check(Cases.locate(y,"story/14/advance")==-1,"wait for training")
	y.toggle_training(0,14)
	y.train_and_advance()
	check(y.chapters(14).front().text.contains("这样也算四棒吧") and y.chapters(14).front().game==first.id,"post-drill line references exact game")
	y.train_and_advance()
	var second := Cases.make(y,false)
	var again := Facts.new()
	tape.attempt = {"acrobat":0,"jumping":false,"failed":false}
	tape.events = [{"type":"control","actor":11}]
	again.committed(event,tape,false,false,false)
	again.facts.baits = [{"pitch":24,"pos":Vector3(.32,.5,-.43),"kind":1,"take":true}]
	second.facts = again.facts
	check(y.accept_game(second) and not y.accept_game(second),"only submitted once")
	check(Cases.locate(y,"story/11/letter")>=0 and y.chapters(11).any(func(e):return e.branch=="miss"),"letter with both attempts")
	check(y.pencil_marks().size()==2 and y.pencil_marks()[1].game==second.id,"two opponents in notebook")
	var file := Save.new(token+"story.json")
	check(file.store(y) and file.restore().d==y.d,"story save")
	var invalid := y.d.duplicate(true)
	invalid.events[Cases.locate(y,"story/11/letter")].actor = 55
	check(not file.valid(invalid),"invalid actor")
	invalid = y.d.duplicate(true)
	invalid.games[0].opposition.rows[0].name = "changed"
	check(not file.valid(invalid),"mismatched starting roster")

func _rematch() -> void:
	var prior := CPU.new()
	var frugal := CPU.new()
	frugal.conserve = true
	var full := RandomNumberGenerator.new()
	var adjusted := RandomNumberGenerator.new()
	full.seed = 3902
	adjusted.seed = full.seed
	var cost := 0.
	var after := 0.
	for i in 10:
		var normal := prior.plan(0,0,[0,3,4],false,true,full)
		var early := frugal.plan(0,0,[0,3,4],false,true,adjusted)
		check(early.target==normal.target and early.style==normal.style and early.reading==normal.reading,"same public decision and scatter")
		check(early.power<=.73,"early pacing")
		cost+=Pitch.cost(normal.kind,normal.power)
		after+=Pitch.cost(early.kind,early.power)
		for cpu in [prior,frugal]: cpu.remember(4,Vector3.ZERO,false,false,0.)
	check(cost>after and full.state==adjusted.state,"lower cost without extra RNG")
	var y := Cases.start()
	y.d.games.append({"facts":{"ace":{"spent":true}}})
	check(y.opposition(0,1).conserve and not y.opposition(1,1).conserve,"rival identity")
	y.d.games.append({"facts":{"ace":{"spent":false}}})
	check(not y.opposition(0,1).conserve,"last direct encounter replaces earlier result")
	summary["cost_sample"] = [snappedf(cost,.01),snappedf(after,.01)]

func _switches() -> void:
	var y := Cases.start()
	y.d.mode = 2
	for i in 4: y.train_and_advance()
	var g := Fixture.new(Fixture.STANCE,1.2)
	g.open(y,{})
	var s := g.match_state
	var pinch := false
	var changed := false
	var request := false
	for i in 1200:
		if s.finished: break
		if s.side==0 and g.signal_text.contains("满垒") and not changed:
			request = true
			var swap: Array = s.order[1].duplicate()
			swap[swap.find(19)] = 20
			check(g.apply_changes(swap,g.roles)=="","replace after request")
			changed = true
		if s.side==1 and changed and not pinch:
			var order: Array = s.order[1].duplicate()
			order[s.cursor[1]] = 24
			check(g.apply_changes(order,g.roles)=="","send pinch hitter")
			check(g.signal_text.contains("宫泽"),"introduction")
			pinch = true
		g.cpu_batch(5300)
		if g.ruling.get("status")!="committed":
			check(false,"pitch did not finish")
			return
		check(s.validation_error()=="","lineup legal after substitutions")
		if not s.finished: g.next_pitch()
	check(s.finished and pinch and request,"played both changes")
	if not s.finished: return
	var log := g.receipt()
	check(log.facts.relieved and log.facts.loaded>0 and log.facts.ph>0,"all three facts observed")
	check(y.accept_game(log) and not y.accept_game(log),"settle once")
	check(Cases.locate(y,"story/19/relieved")>=0 and Cases.locate(y,"story/24/pinch")>=0,"postgame reactions")
	check(log.film.is_empty(),"pinch appearance without synthetic bench clip")
	summary["substitutions"] = {"score":log.score,"pitches":log.total,"loaded":log.facts.loaded,"pinch":log.facts.ph,"changes":log.changes}

func _progress() -> void:
	var y := Cases.start()
	for i in 4: y.train_and_advance()
	var game := Cases.make(y,false)
	game.facts.ace = {"spent":true,"pitches":37,"conserve":false}
	y.accept_game(game)
	y.advance_report()
	y.d.turn = 7
	y.d.schedule[7] = "白岬"
	var open := Fixture.new(Fixture.STANCE,1.2)
	open.open(y,{})
	var state := open.match_state
	state.strikes = 2
	check(not open.talents.awaken(state,1,"last"),"locked before reply")
	for uid in Year.CAST:
		var scene: Dictionary = y.chapters(uid)[0]
		for option in 2:
			var sample := Year.new()
			sample.d = y.d.duplicate(true)
			check(sample.answer(uid,scene.id,option) and not sample.answer(uid,scene.id,1-option),"answer once")
			check(sample.chapters(uid)[0].reply==option and scene.id in sample.d.read_index,"reply and read flag")
		check(y.answer(uid,scene.id,1),"second path")
	check(y.unlocked().size()==5,"unlock each ability")
	var next := Fixture.new(Fixture.STANCE,1.2)
	next.open(y,{})
	var s := next.match_state
	s.strikes = 2
	check(next.talents.awaken(s,1,"last") and not next.talents.awaken(s,1,"last"),"last ball once")
	check(next.talents.pitching(s,.6).radius==.75,"last ball impact")
	s.side = 1
	s.stamina[0] = 0.
	check("ace" in next.talents.options(s,0),"rival skill unlocked")
	s.players[6].name = "芦原"
	check(next.talents.options(s,0).is_empty() and not next.talents.pitching(s,1.).has("speed"),"new pitcher no inherited rival power")
	var restart := Year.new()
	restart.start(2440,y.d.read_index)
	check(restart.unlocked().is_empty() and restart.d.read_index.size()==6,"new run retains only read status")
	var file := Save.new(token+"save.json")
	check(file.store(y) and file.restore().unlocked()==y.unlocked(),"saved unlocks")
	_legacy(Cases.start(),"old")
	var preview := Cases.season(false)
	preview.d.events = preview.d.events.filter(func(e): return not e.has("actor"))
	for record in preview.d.games:
		for field in ["facts","opposition","film"]: record.erase(field)
		record.last_pitches[0].id = 6
		record.last_pitches[0].pitcher = "今井"
		record.final_pitch = {"id":6}
	_legacy(preview,"preview")

func _legacy(previous: Year, name: String) -> void:
	var raw := Marshalls.variant_to_base64(previous.d,false)
	var old := JSON.stringify({"mode":"qingxi-year","version":2,"content":"P6b-1","saved":"2026-12-30","last":previous.d.serial,"payload":raw,"check":raw.sha256_text()})
	var path := token+name+".json"
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(old)
	f.close()
	var saves := Save.new(path)
	var load_old := saves.restore()
	check(load_old!=null and saves.migrated,"read P6b")
	if not load_old: return
	if name=="preview":
		check(load_old.d.games.back().score==previous.d.games.back().score and load_old.d.games.back().last_pitches.is_empty(),"preserve score but reject opposing pitches")
		check(load_old.d.games.back().final_pitch.is_empty() and Cases.locate(load_old,"legacy_battery")>=0,"no opposing pitch replay")
	else: check(load_old.d==previous.d,"no fictional backfill")
	check(saves.store(load_old) and FileAccess.get_file_as_string(path+".v2")==old and saves.restore().d==load_old.d,"keep v2 backup")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	token = OUT+"trial-%d-"%Time.get_ticks_usec()
	_teams()
	_branches()
	_observations()
	_rematch()
	_progress()
	_switches()
	summary.checks = checks
	summary.errors = errors
	var f := FileAccess.open(OUT+"simulation.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(summary,"  ")+"\n")
	f.close()
	print("P6C_TEST ",JSON.stringify(summary))
	quit(int(not errors.is_empty()))
