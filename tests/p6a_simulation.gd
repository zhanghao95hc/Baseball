## E1, F1-F3, T11. Real per-pitch matches and isolated calendar tests are
## reported separately. Test data stays outside the player's save directory.
extends SceneTree
const Year = preload("res://career/year.gd")
const Game = preload("res://career/fixture.gd")
const Save = preload("res://career/year_save.gd")
const DIR := "res://.p6a-captures/"
var errors := []
var checks := 0
var results := {}

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)

func team(seed_value := 2436) -> Year:
	var y := Year.new()
	y.start(seed_value)
	return y

func open_game(y: Year, mode := 2) -> Game:
	y.d.mode = mode
	var g := Game.new(Game.STANCE,1.2)
	g.open(y,{})
	return g

func recruitment() -> void:
	var y := team()
	var d := y.d
	var counts := [0,0,0]
	for uid in d.members: counts[y.player(uid).grade-1]+=1
	check(d.members.size()==16 and counts==[6,5,5] and d.pool.size()==8,"F3 school population")
	check(y.player(20).grade==1 and y.player(22).grade==1,"F3 battery cover")
	check(y.player(24).name=="宫泽" and 24 not in d.order and y.player(24).eye==76,"E3 ninth reserve")
	check(y.missing(d.members,true).is_empty(),"complete September squad")
	check(d.players==team().d.players and d.schedule==team().d.schedule and d.players!=team(10).d.players,"seeded candidates")
	check(y.scout(31)=="" and y.scout(32)=="" and y.scout(33)!="","two full profiles")
	check(y.buy_scouting() and not y.buy_scouting() and d.training[2].type==10,"one slot extra scouting")
	check(y.scout(33)=="" and y.scout(34)=="" and y.scout(35)!="","four profile cap")
	check(y.plan_type(2,0)!="" and y.toggle_training(2,14)!="","cannot reuse spent third slot")
	for i in 6: check(y.pick(i+31)=="","six rookies")
	check(y.pick(37)!="" and y.pick(36)=="" and y.pick(37)=="","replace recruit before signing")
	y.finish_recruit()
	check(d.members.size()==22 and d.pool==[36,38] and d.registered.size()==16,"registration separate")
	check(y.register(11)!="" and y.register(31)!="" and y.register(25)=="" and y.register(31)=="","registration cap / starters")
	y.set_rotation(31)
	check(d.rotation.front()==31 and 19 in d.rotation,"rotation order")
	check(y.valid_line(d.order,d.roles,d.members)=="","opening order")
	var lineup: Array = d.order.duplicate()
	lineup[2] = 24
	check(y.valid_line(lineup,d.roles,d.members)!="","reject non catcher")
	lineup[2] = 22
	check(y.valid_line(lineup,d.roles,d.members)=="","backup catcher accepted")
	lineup[3] = 22
	check(y.valid_line(lineup,d.roles,d.members)!="","duplicate starter blocked")
	var p := y.player(11)
	check(Year.effective(p,"RF").field==p.field-6 and Year.effective(p,"3B").field==p.field-18,"position penalties")
	check(Year.effective(p,"CF").field==p.field,"no permanent deduction")
	for uid in d.members.duplicate():
		if y.player(uid).main=="P": d.members.erase(uid)
	check(y.emergency_need()=="P" and y.supplement(true),"missing pitchers filled")
	var sub := y.player(d.members.back())
	check(sub.control==40 and sub.vmax==120 and sub.pitches==[0,2],"starter emergency profile")
	check(y.auto_line(d.members) and y.valid_line(d.order,d.roles,d.members)=="","restore viable order")
	var full := team()
	full.d.members.append_array(full.d.pool)
	full.d.pool.clear()
	for uid in full.d.members:
		if full.player(uid).main=="C": full.player(uid).main = "1B"
	check(full.emergency_need()=="C" and not full.supplement(false),"full squad requires approval")
	check(full.supplement(true) and full.d.members.size()==24 and full.d.reserve.size()==1,"standby kept")
	check(full.auto_line(full.d.members) and full.emergency_need()=="","rescue completed")

func training() -> void:
	var y := team()
	y.finish_recruit()
	var p := y.player(14)
	check(p.contact==49 and p.xp.contact==8 and p.fatigue==48,"T11 initial")
	y.plan_type(1,0)
	y.plan_type(2,2)
	for i in 2:
		check(y.toggle_training(i,14)=="" and y.toggle_training(i,13)=="","T11 pair drills")
	check(y.toggle_training(2,14)!="","third exercise blocked")
	var t := y.preview(14)
	check(t.contact==50 and t.xp.contact==2 and t.fatigue==64,"T11 two hits")
	check(Year.effective(t,"1B").contact==46 and Year.effective(t,"1B").control==26,"fatigue tier one")
	y.plan_type(2,9)
	check(y.toggle_training(2,14)=="" and y.plan_type(2,1)!="","rest allowed / retarget protection")
	var rested := y.preview(14)
	check(rested.fatigue==40 and p.fatigue==48 and p.contact==49,"T11 preview isolated")
	check(y.train_and_advance()=="" and y.d.turn==2,"T11 turn commit")
	var after := y.player(14)
	check(after.fatigue==28 and after.contact==50 and after.xp.contact==2,"T11 final")
	results.T11 = {"contact":after.contact,"xp":after.xp.contact,"fatigue":[p.fatigue,t.fatigue,rested.fatigue,after.fatigue]}
	check(y.d.shared.get(y.pair_id(13,14))==2 and y.d.pairs.get(y.pair_id(13,14))==1,"two training sessions / one daily relationship point")
	for i in 6: check(y.toggle_training(0,11+i)=="","group of six")
	check(y.toggle_training(0,17)!="","group cap")
	for i in [1,2]:
		check(y.plan_type(i,9)=="" and y.toggle_training(i,14)=="","repeated rest")
	check(y.preview(14).fatigue==0,"fatigue floor")
	var high := after.duplicate(true)
	high.fatigue = 81
	high.field = 12
	check(Year.effective(high,"P").field==1 and Year.effective(high,"P").contact==41,"fatigue tier two / min")
	check(is_equal_approx(Year.stamina(high),(70+.6*high.endurance)*.757),"fatigue and stamina")
	check(Year.threshold(60)==30 and Year.threshold(70)==50,"growth curve")
	Year.award(high,"contact",9000)
	check(high.contact==64 and high.xp.contact==0,"cap and overflow")
	for kind in 10:
		var one := team()
		one.plan_type(0,kind)
		one.toggle_training(0,14)
		var next := one.preview(14)
		check(next.fatigue==48+Year.LOAD[kind],"course fatigue "+str(kind))
		if kind<9:
			var k: String = Year.STATS[kind]
			check(next.xp[k]==one.player(14).xp[k]+Year.XP[kind],"course xp "+k)

func bench_play() -> void:
	var y := team()
	y.finish_recruit()
	y.d.turn = 7
	y.train_and_advance()
	var g := open_game(y,0)
	var s := g.match_state
	check(g.human and s.innings==9 and s.elimination and g.receipt().is_empty(),"manual official game")
	var order: Array = s.order[1].duplicate()
	order[8] = 21
	check(g.apply_changes(order,g.roles)=="" and s.fielder("P")==21,"new pitcher")
	check(g.pitcher_row.left and g.repertoire==[0,4,6] and g.origin.x>0,"left-handed relief")
	check(s.validation_error()=="" and s.version==0 and 19 not in g.bench(),"no reentry / no pitch")
	check(g.apply_changes(y.d.order,g.roles)!="","former pitcher ineligible")
	var swapped := order.duplicate()
	swapped[1] = 11
	swapped[0] = 12
	check(g.can_replace(swapped,g.roles)!="","locked batting order")
	g.select(0)
	g.start()
	check(not g.may_change() and g.apply_changes(order,g.roles)!="","no substitution during delivery")
	g = open_game(y)
	s = g.match_state
	s.side = 1
	s.lines = [[0,0]]
	s.cursor[1] = 8
	s.bases = [16,0,0]
	g.ready_pitch()
	order = s.order[1].duplicate()
	order[5] = 25
	order[8] = 24
	check(g.apply_changes(order,g.roles)=="" and s.bases[0]==25 and s.batter()==24,"pinch runner and pinch hitter")
	check(g.talents.debut and g.next_defense[8]==20 and 16 in g.unavailable,"planned next pitcher")
	check(s.validation_error()=="" and g.substitutions[0].bag==1,"runner inherits original base")
	s.side = 0
	s.bases = [0,0,0]
	g.ready_pitch()
	check(g.next_defense.is_empty() and s.fielder("P")==20 and 24 in g.unavailable,"next defensive half")
	g = open_game(y)
	s = g.match_state
	s.side = 1
	g.eligible = y.d.order+[24]
	g.ready_pitch()
	order = s.order[1].duplicate()
	order[8] = 24
	check(g.can_replace(order,g.roles)!="","cannot run out of pitchers")
	g = open_game(y,1)
	s = g.match_state
	check(not g.human,"non-critical opening")
	s.inning = 7
	g.decide()
	check(g.human,"7th close")
	s.score = [3,0]
	g.decide()
	check(not g.human,"7th three-run gap")
	s.bases[1] = 2
	g.decide()
	check(g.human,"scoring position")
	s.side = 1
	s.bases[1] = 0
	s.cursor[1] = 3
	g.decide()
	check(g.human and g.reason.begins_with("指定球员"),"watched batter")
	s.inning = 9
	s.score = [1,0]
	s.cursor[1] = 4
	g.decide()
	check(g.human and g.reason=="再见机会","walk off")
	g.pending_mode = 2
	g.new_plate = false
	g.decide()
	check(g.human and g.scheme==1,"mid-plate mode locked")
	g.new_plate = true
	g.decide()
	check(not g.human and g.scheme==2,"handoff between PA")
	g.reserved = true
	g.decide()
	check(g.human and not g.reserved,"one-shot reserve")
	g.decide()
	check(not g.human,"reserve consumed")

# Synthetic, final receipts isolate every possible knockout round. Actual
# rule execution is tested separately in full_year() and in the scene driver.
func scenario(y: Year, winner: int) -> Dictionary:
	return {"id":y.season_id(),"finished":true,"winner":winner,"score":[0,0] if winner<0 else [1-winner,winner],
		"hits":1,"strikeouts":4,"people":{19:{"P":29},20:{"P":11},14:{"H":1,"PA":4}},
		"appearances":{11:"CF",13:"C",14:"1B",19:"P",20:"P",24:"PH"},"moment":{"involved":[13,14]}}

func routes() -> void:
	var turns := {}
	for knockout in [7,8,9,11,12,13,14,0]:
		var y := team()
		y.finish_recruit()
		var d := y.d
		var path := []
		d.goal = 2
		check(d.fixtures[9].size()==4 and d.fixtures[14].size()==8,"seeded bracket sizes")
		for i in range(1,25):
			check(d.turn==i and d.phase=="plan" and d.training.size()==3,"calendar "+str(i))
			if i==knockout+1 and knockout in [7,8,9,11,12,13]:
				d.training[0].ids = [19]
				check(y.meeting_available() and y.schedule_meeting()=="","post-loss meeting")
				check(d.training[0].ids==[19] and d.training[1].type==2 and d.training[1].ids.size()<=6,"protect earlier groups")
				d.training[2].ids = [13]
				check(y.schedule_meeting()!="" and d.training.size()==3,"no fourth slot")
			if i==15:
				check(d.seniors.size()==5 and d.members.size()==11 and d.order.has(22),"retirement")
				check(y.transfer(13,14,3) and not y.transfer(24,14,2),"unique transfer")
				check(not y.transfer(24,22,1),"no invented relationship")
			check(y.train_and_advance()=="","advance "+str(i))
			if d.phase!="play": continue
			path.append(i)
			var winner := -1 if not y.official(i) else int(knockout!=i)
			y.player(19).fatigue = 0
			if i==7:
				check(not y.accept_game(scenario(y,-1)) and d.phase=="play","must decide official fixture")
				var alien := scenario(y,1)
				alien.id = "earlier-game"
				check(not y.accept_game(alien),"reject stale receipts")
			var receipt := scenario(y,winner)
			check(y.accept_game(receipt) and d.phase=="report","route final")
			var snapshot := d.duplicate(true)
			check(not y.accept_game(receipt) and d==snapshot,"idempotent game submission")
			check(y.collect() and not y.collect(),"single collection")
			if i==7:
				check(y.player(19).fatigue==10 and y.player(20).fatigue==8,"per-pitcher workload")
				check(y.player(19).xp.control==4 and y.player(24).xp.contact==4 and y.player(11).xp.speed==4 and y.player(13).xp.field==4,"official XP once by role")
			check(y.advance_report() and not y.advance_report(),"single report close")
		check(d.phase=="closed" and d.defeat==knockout and d.archives.size()==5,"complete route")
		check(d.bonus[14].xp==10 and d.cabinet.size()==4 and d.archives[0].clips.size()>0,"memorabilia")
		check(y.player(14).grade==3 and y.player(13).grade==3 and d.archives[1].last.is_empty(),"unplayed seniors")
		check(d.school_history.size()==int(knockout==0) and y.goal_met()==(knockout==0),"school history")
		check(y.train_and_advance()!="" and d.archives.size()==5,"cannot graduate twice")
		var expected := [4]
		for t in [7,8,9,11,12,13,14]:
			if knockout==0 or t<=knockout: expected.append(t)
		expected.append(17)
		check(path==expected,"no games after loss except fall")
		turns[str(knockout)] = path
	results.calendar_inputs = turns

func saves() -> void:
	var path := DIR+"test-%d.json"%Time.get_ticks_usec()
	var save := Save.new(path)
	var y := team()
	y.pick(32)
	y.scout(33)
	check(save.store(y) and save.restore().d==y.d,"seeded recruitment stays put")
	y.finish_recruit()
	y.d.turn = 4
	check(save.store(y),"checkpoint")
	y.train_and_advance()
	check(save.store(y) and save.restore().d.phase=="play","before pitch")
	var invalid := y.d.duplicate(true)
	invalid.order[0] = invalid.order[1]
	check(not save.valid(invalid),"bad batting order")
	var file := FileAccess.open(path+".new",FileAccess.WRITE)
	file.store_string("partial")
	file.close()
	check(save.restore().d.phase=="play","interrupted replacement")
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	check(save.restore().d.phase=="plan" and save.warning!="","previous good backup")
	check(save.store(y) and save.restore().d.phase=="play","rewrite after recovery")
	var future := JSON.stringify({"mode":"qingxi-year","version":Save.VERSION+1})
	file = FileAccess.open(path,FileAccess.WRITE)
	file.store_string(future)
	file.close()
	check(save.restore()==null and save.protected and not save.store(y) and FileAccess.get_file_as_string(path)==future,"preserve future save")

func full_year() -> void:
	var y := team()
	y.finish_recruit()
	var save := Save.new(DIR+"actual-%d.json"%Time.get_ticks_usec())
	var fixtures := []
	for t in range(1,25):
		check(y.d.turn==t and y.train_and_advance()=="","actual turn "+str(t))
		if y.d.phase=="play":
			var g := open_game(y)
			var s := g.match_state
			var scouting := y.scout_report(t)
			check(s.players[6].pitches==scouting.pitches and s.players[6].throw_left==scouting.left and s.players[6].vmax==scouting.vmax,"scout and pitcher agree")
			var guard := 0
			while not s.finished and guard<2200:
				guard += 1
				var version := s.version
				g.cpu_batch(3900)
				if s.version!=version+1 or g.ruling.get("status")!="committed" or s.validation_error()!="":
					check(false,"commit actual pitch "+str(t)+" / "+str(guard))
					return
				if not s.finished: g.next_pitch()
			if not s.finished:
				check(false,"simulation stalled")
				return
			var result := g.receipt()
			check(result.total==g.ump.book.history().size() and result.teams[0].P+result.teams[1].P==s.version,"same umpire")
			check(s.inning>=s.innings and (not s.elimination or s.winner>=0),"legal final")
			var roster: Array = y.d.order
			for uid in roster:
				check(uid in result.appearances and uid not in y.d.seniors,"active participant")
			check(y.accept_game(result) and save.store(y),"report persisted")
			y = save.restore()
			var saved := Game.Clips.restore(y.d.games.back().clip)
			check(saved!=null and saved.id==g.report().sample.tape.id and saved.pitch.samples==g.report().sample.tape.pitch.samples,"restored trajectory")
			if saved:
				var ghost := saved.viewer()
				saved.seek(ghost,saved.end)
				check(ghost.live.ball.distance_to(saved.frames.back().ball)<.1 or ghost.path!=null,"restored playback")
			if t==4: y.collect()
			var snapshot := y.d.duplicate(true)
			check(not y.accept_game(result) and snapshot==y.d and y.advance_report(),"restart report without double XP")
			check(y.d.games.back().has("clip")== (t==4),"only selected clip persists")
			fixtures.append([t,result.score,s.inning,s.version])
		check(save.store(y) and save.restore().d==y.d,"store completed turn "+str(t))
	check(y.d.phase=="closed" and y.d.games.size()>=3 and y.d.archives.size()==5,"playable year")
	results.played_matches = fixtures

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	recruitment()
	training()
	bench_play()
	routes()
	saves()
	full_year()
	results.checks = checks
	results.errors = errors
	var summary := JSON.stringify(results)
	var f := FileAccess.open(DIR+"simulation.json",FileAccess.WRITE)
	f.store_line(summary)
	f.close()
	print("P6A_TEST ",summary)
	quit(0 if errors.is_empty() else 1)
