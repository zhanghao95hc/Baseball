## F1 to F4. Turn confirmation and game receipts are separate commits.
extends "res://career/stories.gd"
const GOALS := ["打出正式赛首安","地区夺冠","全国夺冠"]
const MODES := ["全程操控","关键打席","自动比赛"]
const Rivals = preload("res://career/rivals.gd")
const SCHOOLS := Rivals.SCHOOLS
const ARTICLE := ["旧球棒","加重棒","选球笔记","暗号本","起跑钉鞋","传球手套","牛棚记录","握球图册","冬训手册"]
const NOTES := ["抬头看球，别急着看它落在哪。","先站稳，再把它打远。","看清了再决定挥不挥。","这本暗号，下一页留给你写。","听到手套响再跑。","先把球传到他胸前。","不要害怕投进好球带。","知道手指最后碰到哪里。","第九局也要像第一局一样呼吸。"]
const TIMES := ["四月上旬","四月下旬","五月上旬","五月下旬","六月上旬","六月下旬","七月初","七月中旬","七月下旬","七月末","八月初","八月上旬","八月中旬","八月下旬","九月上旬","九月下旬","十月上旬","十月下旬","十一月","十二月","一月","二月","三月上旬","三月下旬"]
const STAGES := {4:"春季练习赛",7:"地区八强",8:"地区半决赛",9:"地区决赛",11:"全国十六强",12:"全国八强",13:"全国半决赛",14:"全国决赛",17:"秋季练习赛"}
const SEASONS := ["春季招新","备战六月","地区大赛","全国大赛","秋季交接","冬训与毕业"]

func start(source: int, read_index := {}) -> void:
	populate(source)
	d.merge({"year":1,"origin_seed":source,"history":[],"shared":{},"mode":1,"serial":0,
		"school_history":[],"events":[],"read_index":read_index.duplicate(),"targets":{},
		"first_run":{},"last_walkoff":{},"first_pair":[],"first_gift":{},"photos":{},"fills":[]})
	_begin_season(source)

func _begin_season(source: int) -> void:
	d.merge({"phase":"spring","turn":1,"seed":source,"goal":0,"regional":0,"national":0,"wins":0,
		"defeat":0,"hits":0,"games":[],"messages":[],"training_gain":0,"yearbook":[],"fixtures":{},
		"turn_gain":[],"schedule":{},"review":"","autumn":false,"first_hit":"","seen":[],"picked":[],
		"scouted":false,"archives":[],"partners":{},"seniors":[],"cabinet":[]},true)
	# Draw the two knockout routes once. Later rounds choose from disjoint
	# halves of the field. Only Qingxi's actual fixtures generate scores.
	var random := RandomNumberGenerator.new()
	random.seed = source+137
	d.schedule[4] = "白岬"
	d.schedule[17] = "北川"
	for n in [7,15]:
		var names := SCHOOLS.slice(0,7) if n==7 else SCHOOLS.slice(7)
		var rounds := 3 if n==7 else 4
		for i in rounds:
			var group := []
			for j in 1<<i: group.append(names.pop_at(random.randi_range(0,names.size()-1)))
			var turn := (7 if n==7 else 11)+i
			d.fixtures[turn] = group
			d.schedule[turn] = group[random.randi_range(0,group.size()-1)]
	d.messages = ["白石把暗号本摊在桌上。先给新同学留几个位置吧。" if d.year==1 else "四月的第一场雨停了。新名单上，还有八个空格。"]

func next_year() -> bool:
	if d.phase!="closed" or d.year>=3: return false
	var summary := {}
	for k in ["year","seed","defeat","regional","national","wins","hits","goal","training_gain","schedule",
			"partners","games","archives","seniors","yearbook","cabinet","first_hit","review","members"]:
		summary[k] = d[k].duplicate() if d[k] is Array or d[k] is Dictionary else d[k]
	d.history.append(summary)
	for uid in d.pool: d.players.erase(uid)
	d.pool.clear()
	d.year += 1
	var seed_value: int = d.origin_seed+104729*(d.year-1)
	_begin_season(seed_value)
	tryouts(seed_value,d.year)
	_register_team()
	d.serial += 1
	return true

func _register_team() -> void:
	d.registered = d.order.duplicate()
	for uid in d.members:
		if d.registered.size()==16: break
		if uid not in d.registered: d.registered.append(uid)
	set_rotation(d.order[d.roles.find("P")])
	if d.captain not in d.members: d.captain = 14 if d.members.has(14) else d.order[0]
	if d.focus_id not in d.members: d.focus_id = d.captain

func _retire() -> void:
	d.seniors = seniors()
	for uid in d.seniors: d.members.erase(uid)
	d.registered = d.members.slice(0,16)
	# A normal retirement frees places. Full-roster standby changes still
	# require explicit confirmation via the supplemental recruitment screen.
	var added := []
	while emergency_need()!="" and d.members.size()<24:
		if not supplement(false): break
		var uid: int = d.members.back()
		added.append(uid)
		d.fills.append({"year":d.year,"uid":uid,"role":player(uid).main})
	if not auto_line(d.members,19): return
	_register_team()
	var note := "白石把钥匙放在桌上。今天起，交给你们开门。" if 13 in d.seniors else "学长把钥匙放在桌上。今天起，交给你们开门。"
	if added.size(): note = "自动补招 %d 人，已重排先发。新队长  %s"%[added.size(),player(d.captain).name]
	d.messages.push_front(note)
	post("retire",0,d.seniors,"九月的钥匙",note,"三年级退队，接棒名单已开放。",24)


func period() -> int:
	var t: int = d.turn
	return 0 if t<=4 else 1 if t<=6 else 2 if t<=10 else 3 if t<=14 else 4 if t<=19 else 5

func official(turn: int) -> bool:
	return turn in [7,8,9,11,12,13,14]

func scheduled(turn: int) -> bool:
	if not d.schedule.has(turn): return false
	if not official(turn): return true
	if d.defeat and turn>d.defeat: return false
	return turn<11 or d.regional==3

func scout_report(turn: int) -> Dictionary:
	return opposition(SCHOOLS.find(d.schedule[turn]),d.year)

func opposition(index: int, n: int) -> Dictionary:
	var report := Rivals.report(index,n)
	report.conserve = false
	if report.key=="00-05" and n==d.year:
		var last := last_duel()
		report.conserve = last.get("spent",false)
	return report

func upcoming() -> int:
	for i in range(d.turn,25):
		if scheduled(i): return i
	return 0

func event() -> String:
	if d.phase=="closed": return "毕业仪式"
	if scheduled(d.turn): return STAGES[d.turn]
	if d.turn in [5,6]: return "确定轮值与正式名单"
	if d.turn==10: return "出征全国" if d.regional==3 else "夏季复盘"
	if d.defeat and d.turn<15: return "淘汰后专项训练"
	if d.turn==15: return "三年级退队"
	if d.turn==16: return "秋季补招"
	if d.turn in [18,19]: return "传承交接"
	if d.turn==24: return "毕业仪式"
	return "冬季集训" if d.turn>=20 else "春季训练"

func eligible() -> Array:
	return d.registered if d.turn>=7 and d.turn<=14 else d.members

func goal_met() -> bool:
	return [d.hits>0,d.regional==3,d.national==4][d.goal]

func finish_recruit() -> void:
	if d.phase not in ["spring","autumn"]: return
	admit()
	d.seen.clear()
	d.scouted = false
	if d.phase=="autumn": d.autumn = true
	d.phase = "plan"
	d.serial += 1

# A meeting suggests a group in an unused slot. It cannot award experience,
# erase the current plan or add a fourth slot after elimination.
func meeting_available() -> bool:
	return d.phase=="plan" and (d.turn>=20 or (d.defeat>0 and d.turn<15))

func meeting() -> Dictionary:
	var lost: bool = d.turn<15
	var report: Dictionary = d.games.back()
	var kind := 2 if report.strikeouts>=3 else 0
	var ids := []
	var topic: String = "上次对 "+report.opponent+"，我们被三振了 %d 次。"%report.strikeouts
	var quote := "低球再多看一眼。用这组球，赌一赌谁忍得住。"
	if kind==0:
		topic = "对 "+report.opponent+" 一共打出 %d 支安打。"%report.hits
		quote = "别急着把球打出墙，试试连续三次用棒芯碰到它。"
	if lost:
		for uid in d.order:
			if uid in report.appearances and player(uid).main!="P":
				ids.append(uid)
				if ids.size()==6: break
	else:
		kind = [5,7,3,0,4][d.turn-20]
		quote = ["把手套当靶，传到我胸口这里。","下一球换握法，我来猜是什么球。",
			"白石的手套放回柜里了。这回，换你来比暗号。",
			"场地还没化冻，今天去走廊练短挥。","跑过一垒再回头，别让春天等太久。"][d.turn-20]
		topic = "冬训    /    "+TIMES[d.turn-1]+"    ·    青汐高中"
		for uid in d.members:
			var man := player(uid)
			if kind==7 and man.main!="P": continue
			if kind==3 and man.main!="C": continue
			if kind==5 and man.main not in ["RF","LF","CF"]: continue
			ids.append(uid)
			if ids.size()==6: break
	return {"speaker":player(d.captain).name,"topic":topic,"line":quote,"kind":kind,"ids":ids}

func schedule_meeting() -> String:
	if not meeting_available(): return "本回合没有交流训练"
	var tip := meeting()
	for i in 3:
		if d.training[i].type==10 or d.training[i].ids.size(): continue
		var group := []
		var key: String = STATS[tip.kind]
		for uid in tip.ids:
			if workload(uid)<2 and player(uid)[key]<player(uid).cap[key]: group.append(uid)
		if group.is_empty(): return "队员已完成两次训练或达到能力上限"
		d.training[i] = {"type":tip.kind,"ids":group}
		return ""
	return "没有空闲时段，可在训练安排中调整"

func season_id() -> String:
	return "year%d-%d-turn%d"%[d.year,d.seed,d.turn]

func pair_id(a: int,b: int) -> String:
	return "%d/%d"%[mini(a,b),maxi(a,b)]

func bond(ids: Array, amount: int, counted: Dictionary) -> void:
	for a in ids:
		for b in ids:
			if a>=b: continue
			var key := pair_id(a,b)
			if amount==1: d.shared[key] = mini(2,d.shared.get(key,0)+1)
			if counted.has(key): continue
			var old: int = d.pairs.get(key,0)
			d.pairs[key] = mini(10,old+amount)
			pair_progress(a,b,key,old,amount)
			counted[key] = true

func mentor_choices(senior: int) -> Array:
	var out := [0]
	for junior in d.members:
		var relation := pair_id(senior,junior)
		if d.pairs.get(relation,0)<2 and d.shared.get(relation,0)<2: continue
		var taken := false
		for uid in d.partners:
			if uid!=senior and d.partners[uid].to==junior: taken = true
		if not taken: out.append(junior)
	return out

func transfer(senior: int, junior: int, kind: int) -> bool:
	if d.phase!="plan" or senior not in d.seniors or kind not in range(9): return false
	if junior not in mentor_choices(senior): return false
	if junior: d.partners[senior] = {"to":junior,"type":kind}
	else: d.partners.erase(senior)
	return true

func handover(uid: int) -> int:
	var m: Dictionary = d.partners.get(uid,{})
	return m.get("type",3 if player(uid).main=="C" else 0)

func issues() -> String:
	if emergency_need()!="": return "先补招适任社员，再完成排阵"
	if d.captain not in d.members: return "请选择一名在队队长"
	var line_error := valid_line(d.order,d.roles,eligible())
	if line_error!="": return line_error
	if d.turn==6:
		if d.registered.size()<9 or d.registered.size()>16: return "正式名单须有 9 至 16 名球员"
		if valid_line(d.order,d.roles,d.registered)!="": return "先发须在正式名单内"
		for uid in d.rotation:
			if uid not in d.registered or penalty(player(uid),"P")==18: return "轮值投手尚未登记"
	return ""

func pitchers() -> Array:
	var ids := []
	for uid in d.registered:
		if penalty(player(uid),"P")<18: ids.append(uid)
	return ids

func set_rotation(first: int) -> void:
	var options := pitchers()
	if first not in options: return
	var start_index := options.find(first)
	d.rotation = options.slice(start_index)+options.slice(0,start_index)

func set_starter(uid: int) -> void:
	var place: int = d.roles.find("P")
	if place<0 or not d.registered.has(uid): return
	var current: int = d.order.find(uid)
	if current>=0:
		# A two-way starter stays in his batting slot. The outgoing pitcher
		# takes over that player's former position.
		d.roles[place] = d.roles[current]
		d.roles[current] = "P"
	else: d.order[place] = uid

func train_and_advance() -> String:
	if d.phase!="plan": return "本回合已处理"
	var problem := issues()
	if problem!="": return problem
	d.turn_gain.clear()
	var counted := {}
	for slot in d.training:
		if slot.type<9: bond(slot.ids,1,counted)
	for uid in d.members:
		var after := preview(uid)
		var before := player(uid)
		var specialty := training_bonus(uid)
		if specialty>=0:
			d.turn_gain.append("%s  %s  传承 +10 经验"%[before.name,COURSES[specialty]])
			d.bonus.erase(uid)
		for j in STATS.size():
			var k: String = STATS[j]
			if after[k]!=before[k]:
				d.training_gain += after[k]-before[k]
				d.turn_gain.append("%s  %s  %d → %d"%[before.name,ATTR[j],before[k],after[k]])
		d.players[uid] = after
	after_drills()
	d.serial += 1
	if scheduled(d.turn): d.phase = "play"
	else: _end_turn()
	return ""

func accept_game(receipt: Dictionary) -> bool:
	if d.phase!="play" or receipt.get("id")!=season_id() or not receipt.get("finished",false): return false
	var formal := official(d.turn)
	if formal and receipt.winner<0: return false
	var log: Dictionary = receipt.duplicate(true)
	log.turn = d.turn
	log.year = d.year
	log.title = STAGES[d.turn]
	log.opponent = d.schedule[d.turn]
	d.games.append(log)
	for uid in log.appearances:
		var p := player(uid)
		var role: String = log.appearances[uid]
		var numbers: Dictionary = log.people.get(uid,{})
		var pitches: int = numbers.get("P",0)
		var stat := "control" if role=="P" else "speed" if role in ["RF","LF","CF"] else "contact" if role=="PH" else "field"
		var extra := 0
		if formal:
			var before: int = p[stat]
			award(p,stat,4)
			extra = 4
			if p[stat]>before:
				d.training_gain += 1
				d.turn_gain.append("%s  %s  %d → %d"%[p.name,ATTR[STATS.find(stat)],before,p[stat]])
		p.fatigue += 6+2*floori(pitches/10.)
		p.log.append({"year":d.year,"turn":d.turn,"opponent":log.opponent,"score":log.score,"role":role,
			"pitches":pitches,"hits":numbers.get("H",0),"pa":numbers.get("PA",0),"xp":extra,"stat":stat})
	if formal:
		bond(log.appearances.keys(),2,{})
		d.hits += log.hits
		if d.first_hit=="" and log.hits>0: d.first_hit = log.title+"  对 "+log.opponent
		if log.winner==1:
			d.wins += 1
			if d.turn<10: d.regional+=1
			else: d.national+=1
			if d.national==4: d.school_history.append(year_name(d.year)+"  全国冠军  对 "+log.opponent)
		else:
			d.defeat = d.turn
			d.review = "复盘建议    "+("识球练习，练习放过边角球" if log.strikeouts>=3 else "抛球打击，寻找棒芯位置")
	record_game(log,formal)
	observe_game(log)
	d.serial += 1
	d.phase = "report"
	return true

func collect() -> bool:
	if d.phase!="report": return false
	var game: Dictionary = d.games.back()
	if game.id in d.yearbook: return false
	d.yearbook.append(game.id)
	d.serial += 1
	return true

func advance_report() -> bool:
	if d.phase!="report": return false
	if d.games.back().id not in d.yearbook: d.games.back().erase("clip")
	_end_turn()
	return true

func _end_turn() -> void:
	for uid in d.members:
		var p := player(uid)
		p.fatigue = clampi(p.fatigue-12,0,100)
	d.messages = d.turn_gain.duplicate()
	if d.defeat==d.turn: d.messages.push_front(d.review)
	if d.turn==10 and d.regional==3: d.messages.push_front("地区冠军。行李装好了，下一站是全国赛。")
	if d.turn==14: _retire()
	if d.turn==24:
		_graduate()
		d.phase = "closed"
	else:
		d.turn += 1
		d.phase = "plan"
		reset_plan()
		if d.focus_id not in eligible(): d.focus_id = d.order[0]
		if official(d.turn) and scheduled(d.turn) and d.rotation.size():
			set_starter(d.rotation[d.wins%d.rotation.size()])
	d.serial += 1

func seniors() -> Array:
	if d.seniors.size(): return d.seniors
	var ids := []
	for uid in d.members:
		if player(uid).grade==3: ids.append(uid)
	return ids

func _graduate() -> void:
	# Unused gifts expire in March. Awards for the new cohort are issued once.
	d.bonus.clear()
	for uid in d.seniors:
		var p := player(uid)
		var moments := []
		for season in d.history+[d]:
			for game in season.games:
				if game.id in season.yearbook and uid in game.appearances and uid in game.moment.involved:
					moments.append(game.moment.duplicate(true))
		var info := {"name":p.name,"number":p.number,"id":uid,"last":p.log.back().duplicate(true) if p.log.size() else {},
			"clips":moments,"gift":ARTICLE[handover(uid)],"to":0}
		if d.partners.has(uid):
			var hand: Dictionary = d.partners[uid]
			info.to = hand.to
			if d.first_gift.is_empty(): d.first_gift = {"year":d.year,"from":uid,"to":hand.to,"type":hand.type,"gift":info.gift}
			if d.year<3: d.bonus[hand.to] = {"from":uid,"type":hand.type,"note":NOTES[hand.type],"xp":10}
		else: d.cabinet.append(info.gift+" · "+p.name)
		d.archives.append(info)
	for uid in d.members: player(uid).grade += 1
	leave_notebook()
	post("graduate",0,d.seniors,"把名字留在这里","棒球部的钥匙只有一把，接下来轮到你们了。","%d 位毕业生的档案已封存。"%d.archives.size(),24)
