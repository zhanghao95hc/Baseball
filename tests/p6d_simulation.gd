## C5 / C6 / F6 / H2. A deterministic umpire test plus detached station
## receipts to cover all five payouts, corruption and replay boundaries.
extends SceneTree
const Run = preload("res://expedition/run.gd")
const Game = preload("res://expedition/fixture.gd")
const Store = preload("res://expedition/save.gd")
const Quick = preload("res://simulation/quick_game.gd")
const Cases = preload("res://rules/examples.gd")
const OUT := "res://.p6d-captures/"
var checks := 0
var errors := []
var report := {}
var token := ""

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		errors.append(label)
		push_error(label)

func _start(source := 201, uid := 19) -> Run:
	var t := Run.new()
	t.assemble(source,uid)
	return t

func _out(g) -> void:
	var s = g.match_state
	var r: Dictionary = g.ump.submit(g.ump.ticket("normal"),[Cases.hit(),Cases.glove(2,s.fielder("CF")),Cases.settled(2.6)])
	check(r.status=="committed" and s.validation_error()=="","legal fly out")
	check(s.version==s.plate-1 and s.pitch_count[0]+s.pitch_count[1]==s.version,"one pitch and PA per out")

func _r13() -> void:
	var q := Quick.new(Quick.STANCE,1.2)
	q.setup(1,1,{},201)
	for i in 18: _out(q)
	var fast := q.match_state
	check(fast.finished and fast.winner==-1 and fast.inning==3 and fast.score==[0,0],"R13 quick tie")
	var rows := []
	for replace_pitcher in [false,true]:
		var t := _start()
		if not replace_pitcher:
			# Swap batting slots with the LF. A pinch hitter for the ninth
			# batter will stay in left field for the following defensive half.
			var starters: Array = t.d.order.duplicate()
			var positions: Array = t.d.roles.duplicate()
			starters[7] = t.d.order[8]
			starters[8] = t.d.order[7]
			positions[7] = "P"
			positions[8] = "LF"
			check(t.lock_line(starters,positions),"move pitcher to 8")
		var game := Game.new(Game.STANCE,1.2)
		game.open(t,{})
		var s := game.match_state
		check(s.elimination and s.innings==3,"tour format")
		for i in 17: _out(game)
		game.ready_pitch()
		var order: Array = s.order[1].duplicate()
		var ninth: int = order[8]
		order[8] = 24
		check(s.batter()==ninth and game.apply_changes(order,game.roles)=="","pinch at ninth")
		check(s.batter()==24 and ninth in game.unavailable and s.plate==18,"substitution costs no plate")
		_out(game)
		game.ready_pitch()
		var current: int = s.order[1][8]
		check(current==(20 if replace_pitcher else 24),"legal defensive replacement")
		check(not s.finished and s.inning==4 and s.side==0 and s.outs==0 and s.bases==[0,s.order[0][8],0],"R13 away runner")
		check(s.cursor==[0,0] and s.pitch_count==[9,9] and s.plate==19,"no extra pitch or PA for visitors")
		for i in 3: _out(game)
		check(s.side==1 and s.outs==0 and s.bases==[0,current,0] and s.batter()==s.order[1][0],"current previous batter placed")
		check(s.pitch_count==[9,12] and s.plate==22 and s.cursor==[3,0],"no extra pitch or PA for home")
		check(game.ump.book.teams[1].PA==9 and game.ump.book.teams[0].PA==12 and game.ump.book.history().size()==21,"C6 count")
		check(game.ump.book.people[24].PA==1 and game.ump.book.people.get(20,{}).get("PA",0)==0,"no unearned appearance")
		rows.append({"ninth":ninth,"pinch":24,"runner":current,"pitch_count":s.pitch_count.duplicate(),"next_pa":s.plate})
		var win := game.ump.submit(game.ump.ticket("normal"),[Cases.hit(),Cases.ball_out()])
		check(win.walkoff and s.winner==1 and s.score==[0,2] and s.finished,"extras end on walkoff")
	report.r13 = {"quick_innings":fast.inning,"quick_winner":fast.winner,"elimination_bottom_four":rows}

func _sample(t: Run, win := true) -> Dictionary:
	var score := [int(not win),int(win)]
	var remaining: Dictionary = t.d.energy.duplicate()
	var starter: int = t.d.order[t.d.roles.find("P")]
	remaining[starter] = 0.0
	return {"id":t.season_id(),"finished":true,"won":win,"score":score,"lines":[[0,0],[0,0],score.duplicate()],
		"rival":t.rival(),"rest":remaining,"total":60,"order":t.d.order.duplicate(),"roles":t.d.roles.duplicate(),
		"counts":[18,0,0,0,0,0,0]}

func _routes() -> void:
	var cards := {}
	var visits := {}
	for uid in Run.CAPTAINS:
		for source in range(1,21):
			var t := _start(source,uid)
			var a := t.d
			check(a.members.size()==12 and t.bench().size()==3 and a.energy.size()==2,"12 players with two pitchers")
			check(t.valid_line(a.order,a.roles,a.members)=="" and uid in a.order and 24 in t.bench(),"legal starters")
			var copy := _start(source,uid)
			check(copy.d==a and t.unlocked()==[Run.GIFTS[uid]],"reproducible start and captain")
			for i in range(1,6):
				check(t.choices().size()==(2 if i in [2,4] else 1),"forks")
				if t.choices().size()==2: a.pick = source%2
				visits[t.rival()] = true
				var game := _sample(t)
				var first: int = a.order[a.roles.find("P")]
				check(t.settle(game) and not t.settle(game),"idempotent settlement")
				check(is_equal_approx(a.energy[first],.4*Run.stamina(t.player(first))),"40 percent recovery")
				for p in a.energy:
					check(a.energy[p]<=Run.stamina(t.player(p)),"ceiling")
				if i==5: break
				check(a.phase=="reward" and a.offers.size()==3,"three offers")
				for name in a.offers: check(a.offers.count(name)==1 and t.count_of(name)<2,"different awards and cap")
				var key: String = a.offers[0]
				var target: int = t.targets(key).front()
				var before := a.duplicate(true)
				check(not t.claim(i+1,key,target) and not t.claim(i,key,-1) and a==before,"reject stale claim and bad recipient")
				check(t.claim(i,key,target) and not t.claim(i,key,target),"one award per station")
				check(t.count_of(key)<=2 and t.valid_line(a.order,a.roles,t.eligible())=="","reward safety")
				if key=="video":
					check(a.video.size()==t.choices().size(),"scout all candidates at fork")
					for opponent in a.video:
						var pitches: Array = a.video[opponent].counts
						check(pitches.reduce(func(n,v): return n+v,0)==36,"only historical sample")
				elif key=="relief":
					check(a.members.size()==12 and target not in a.members and a.energy.size()==2+t.count_of(key),"new reliever")
				else:
					var attr: String = Run.TRAIN[key]
					check(t.player(target)[attr]==mini(before.players[target][attr]+6,t.player(target).cap[attr]),"target only")
				cards[key] = cards.get(key,0)+1
			check(a.phase=="finished" and a.offers.is_empty() and a.claims.size()==4 and t.history.size()==1 and t.history[0].wins==5,"no fifth award")
			copy.assemble(source,uid,t.history)
			check(copy.d==_start(source,uid).d and copy.history.size()==1 and copy.records_for(copy.rival()).games==1,"only history crosses runs")
			check(copy._film(copy.rival()).source=="历次交手","previous observations take priority")
	check(cards.size()==5 and visits.size()==22,"all prizes and schools")
	report.routes = {"sample_tours":60,"awards":cards,"schools":visits.size()}

func _write(path: String, body: String) -> void:
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(body)
	f.close()

func _saves() -> void:
	var t := _start(214,14)
	var path := token+"-tour.json"
	var save := Store.new(path)
	check(save.store(t),"seed and team stored")
	var bad := _sample(t)
	bad.score = [1,1]
	check(not t.settle(bad),"tied receipt blocked")
	check(t.settle(_sample(t)) and save.store(t),"save reward candidates")
	var offers: Array = t.d.offers.duplicate()
	var before := t.d.duplicate(true)
	_write(path+".new","partial")
	t = Store.new(path).restore()
	check(t!=null and t.d==before and t.d.offers==offers,"T14 restore same offers and stamina")
	var corrupt := before.duplicate(true)
	corrupt.offers.reverse()
	check(not save.valid(corrupt,[]),"reject rerolled cards")
	corrupt = before.duplicate(true)
	corrupt.energy[21]+=1
	check(not save.valid(corrupt,[]),"reject invalid recovery")
	check(t.claim(1,"bat",14) and save.store(t),"award")
	t = Store.new(path).restore()
	check(t.d.turn==2 and t.player(14).contact==55 and not t.claim(1,"bat",14),"T14 once")
	check(t.settle(_sample(t,false)) and save.store(t),"after loss")
	var over := Store.new(path).restore()
	check(over.d.phase=="finished" and over.history.size()==1 and over.history[0].wins==1,"sealed result")
	var next := _start()
	next.assemble(214,14,over.history)
	check(next.player(14).contact==49 and next.d.claims.is_empty() and save.store(next),"T14 clean start")
	_write(path,"broken")
	var rescue := save.restore()
	check(rescue and rescue.d==over.d and save.warning!="","recover previous checkpoint")
	check(save.store(rescue) and save.restore().history.size()==1,"no duplicate results on rescue")
	var future := JSON.stringify({"mode":"qingxi-expedition","version":2,"content":"future"})
	_write(path,future)
	check(not save.restore() and save.protected and not save.store(t) and FileAccess.get_file_as_string(path)==future,"future file protected")
	_write(path,"incomplete")
	_write(path+".bak","also incomplete")
	check(not save.restore() and save.protected and not save.store(next),"double corruption")
	var first := _start(108,19)
	check(first.settle(_sample(first)) and first.claim(1,"video",0),"select film")
	check(save.valid(first.d,first.history) and first.d.video.size()==2,"both previews survive")
	check(first.settle(_sample(first)) and first.d.video.is_empty(),"film expires")
	report.t14 = {"offers":offers,"before":49,"reward":55,"restart":49,"backup":true,"protected":true}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	token = OUT+"case-%d"%Time.get_ticks_usec()
	_r13()
	_routes()
	_saves()
	report.checks = checks
	report.errors = errors
	var f := FileAccess.open(OUT+"simulation.json",FileAccess.WRITE)
	f.store_line(JSON.stringify(report,"  "))
	f.close()
	print("P6D_TEST ",JSON.stringify(report))
	quit(int(errors.size()>0))
