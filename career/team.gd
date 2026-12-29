## E1, F3. Stable school IDs are independent of batting slot and jersey.
extends RefCounted
const State = preload("res://rules/match_state.gd")
const Roster = preload("res://simulation/roster.gd")
const STATS := ["contact","power","eye","field","speed","arm","control","spin","endurance"]
const ATTR := ["击球","力量","选球","守备","速度","臂力","控球","变化","耐力"]
const POS := ["P","C","1B","2B","3B","SS","LF","CF","RF"]
const POS_NAME := ["投手","捕手","一垒","二垒","三垒","游击","左外","中外","右外"]
const COURSES := ["抛球打击","力量训练","识球练习","捕手研判","折返跑","外野长传","牛棚控球","变化球","耐力跑","恢复","追加考察"]
const XP := [12,12,10,10,12,12,12,12,12,0,0]
const LOAD := [8,8,5,5,8,8,10,10,10,-24,0]
const GRADES := [1,1,3,2,2,3,2,3,1,1,2,1,3,3,1,2]
const SECOND := [["RF"],["SS"],["1B"],["3B"],["LF"],["1B"],["2B"],["RF"],[]]
const BENCH := [["小野","P",["RF"],false,133,[0,5,2]],["成海","P",["1B"],true,137,[0,4,6]],
	["伊吹","C",["1B"],false],["栗原","2B",["SS","3B"],false],["宫泽","LF",[],false],
	["青木","3B",["1B","2B"],true],["舟木","RF",["CF","LF"],false]]
const ROOKIES := ["矢岛","星野","森","山下","柳","西村","松冈","清水","岸","石原","若叶","吉井","藤原","渡边","吉田","坂口"]
const WISH := ["把球打进两名外野手之间","让球越过外墙","学会放过低球","练好转身接传","练好起跑第一步","把回传送进手套","把直球压到低角","学会藏住握法","第九局也能投进好球带"]
var d := {}

static func role_name(code: String) -> String:
	return POS_NAME[POS.find(code)]

func player(uid: int) -> Dictionary:
	return d.players[uid]

func _add(uid: int, row: Dictionary, grade: int, secondary: Array, number: int) -> void:
	row.merge({"id":uid,"grade":grade,"main":row.position,"sub":secondary.duplicate(),"number":number,
		"throw_left":bool(row.get("throw_left",row.left and row.position in ["P","1B","CF","RF","LF"])),
		"xp":{},"cap":{},"fatigue":0,"log":[],"wish":0,"pitches":[0,1,2],"school":1},false)
	for stat in STATS:
		row.xp[stat] = 0
		row.cap[stat] = mini(99,row[stat]+15)
	d.players[uid] = row

func _base(title: String, role: String, left: bool, standard := 40) -> Dictionary:
	var p := {"name":title,"position":role,"left":left,"vmax":120 if role=="P" else 0}
	for stat in STATS: p[stat] = standard
	return p

func populate(source: int) -> void:
	var state := State.new("school")
	Roster.assign(state)
	d = {"seed":source,"members":[],"players":{},"registered":[],"reserve":[],"seniors":[],"pool":[],
		"order":state.order[1].duplicate(),"roles":State.DEFAULT_DEFENSE[1].duplicate(),"seen":[],
		"picked":[],"scouted":false,"captain":13,"rotation":[19,20],"focus_id":14,"next_id":31,
		"training":[],"partners":{},"pairs":{},"archives":[],"cabinet":[],"bonus":{},"watch":[]}
	for i in 16:
		var uid := i+11
		if i<9:
			_add(uid,state.players[uid],GRADES[i],SECOND[i],i+1)
		else:
			var info: Array = BENCH[i-9]
			var row := _base(info[0],info[1],info[3],49)
			row.merge({"field":57+i%5,"arm":58,"speed":48+i%4*5,"eye":54},true)
			if info[1]=="P":
				row.merge({"control":65 if uid==20 else 51,"spin":54 if uid==20 else 71,
					"endurance":55,"vmax":info[4],"pitches":info[5].duplicate()},true)
			elif uid==24:
				row.merge({"contact":62,"power":59,"eye":76,"speed":48,"field":65,"arm":74,"control":30,"spin":30,"endurance":50},true)
			elif uid==22:
				row.merge({"field":64,"arm":70},true)
			_add(uid,row,GRADES[i],info[2],i+1)
		d.members.append(uid)
	d.registered = d.members.duplicate()
	d.players[14].xp.contact = 8
	d.players[14].fatigue = 48
	tryouts(source,1)

func free_number() -> int:
	var numbers := {}
	for uid in d.members+d.pool: numbers[player(uid).number] = true
	for i in range(1,100):
		if not numbers.has(i): return i
	return 99

func tryouts(source: int, academic_year: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = source+4701
	var names := ROOKIES.duplicate()
	if academic_year==2: names = ["春日","岛田","小泉","新谷","水原","雨宫","早坂","花田","竹内","佐仓","秋山","藤井"]
	if academic_year==3: names = ["凉森","高桥","原野","日比","宫本","木下","江川","朝比奈","长野","久保","森下","浅见"]
	for i in 8:
		var role: String = ["P","C","SS","1B","CF","3B","RF","P"][i]
		var uid: int = d.next_id
		d.next_id += 1
		var row := _base(names.pop_at(random.randi_range(0,names.size()-1)),role,random.randf()<.4)
		for j in 9: row[STATS[j]] = random.randi_range(34,58)
		var perk: int = [6,3,4,1,4,0,5,7][i]
		row[STATS[perk]] = random.randi_range(66,81)
		row[STATS[(perk+2)%9]] = random.randi_range(59,70)
		if role=="P":
			row.vmax = random.randi_range(121,137)
			row.pitches = [0,5,2] if i==0 else [0,1,6]
		_add(uid,row,1,[[],["1B"],["2B"],["LF"],["RF","LF"],["SS"],["LF"],[]][i],free_number())
		player(uid).wish = random.randi_range(0,8 if role=="P" else 5)
		d.pool.append(uid)
	reset_plan()

func reset_plan() -> void:
	d.training = [{"type":0,"ids":[]},{"type":6,"ids":[]},{"type":9,"ids":[]}]

func strengths(uid: int) -> String:
	var row := player(uid)
	var top := STATS.duplicate()
	top.sort_custom(func(a,b): return row[a]>row[b])
	return ATTR[STATS.find(top[0])]+"、"+ATTR[STATS.find(top[1])]

func scout(uid: int) -> String:
	if not d.pool.has(uid) or d.seen.has(uid): return ""
	if d.seen.size()>=4: return "本次已完成四人考察"
	if d.seen.size()==2 and not d.scouted: return "可用第三时段追加考察两人"
	d.seen.append(uid)
	return ""

func buy_scouting() -> bool:
	if d.scouted or d.seen.size()!=2 or not d.training[2].ids.is_empty(): return false
	d.scouted = true
	d.training[2].type = 10
	return true

func pick(uid: int) -> String:
	if uid not in d.pool: return "这名学生已不在候选名单"
	if d.picked.has(uid): d.picked.erase(uid)
	elif d.picked.size()>=6 or d.members.size()+d.picked.size()>=24: return "最多招六人，校队上限二十四人"
	else: d.picked.append(uid)
	return ""

func admit() -> void:
	for uid in d.picked:
		d.members.append(uid)
		d.pool.erase(uid)
	d.picked.clear()

func missing(ids: Array, autumn := false) -> Array:
	var gaps := []
	var count := 0
	for uid in ids:
		if autumn and player(uid).grade==3: continue
		count += 1
	for role in POS:
		var found := false
		for uid in ids:
			var row := player(uid)
			if (not autumn or row.grade!=3) and penalty(row,role)<18:
				found = true
				break
		if not found: gaps.append(role_name(role))
	if count<9: gaps.append("缺 %d 人"%(9-count))
	return gaps

func emergency_need() -> String:
	var gaps := missing(d.members)
	if "投手" in gaps: return "P"
	if "捕手" in gaps: return "C"
	if d.members.size()<9: return POS[POS_NAME.find(gaps[0])] if gaps[0] in POS_NAME else "LF"
	return ""

func standby() -> int:
	for uid in d.members:
		if uid not in d.registered and uid not in d.order and player(uid).main not in ["P","C"]: return uid
	return 0

func supplement(confirmed: bool) -> bool:
	var role := emergency_need()
	if role=="": return false
	if d.members.size()>=24:
		var other := standby()
		if not confirmed or not other: return false
		d.reserve.append(other)
		d.members.erase(other)
	var uid: int = d.next_id
	d.next_id += 1
	var row := _base("社员"+str(uid),role,false)
	if role=="P": row.pitches = [0,2]
	_add(uid,row,1,[],free_number())
	d.members.append(uid)
	if d.registered.size()<16: d.registered.append(uid)
	return true

static func penalty(row: Dictionary, role: String) -> int:
	if row.main==role: return 0
	return 6 if row.sub.has(role) else 18

static func tired(fatigue: int) -> int:
	return 9 if fatigue>=80 else 4 if fatigue>=60 else 0

static func effective(row: Dictionary, role: String) -> Dictionary:
	var copy := row.duplicate()
	copy.position = role
	for key in ["contact","field","control"]:
		copy[key] = maxi(1,row[key]-tired(row.fatigue)-(penalty(row,role) if key=="field" else 0))
	return copy

static func stamina(row: Dictionary) -> float:
	return (70.+.6*row.endurance)*(1.-.003*row.fatigue)

func valid_line(order: Array, roles: Array, eligible: Array, battery := true) -> String:
	if order.size()!=9 or roles.size()!=9: return "先发需九人"
	for i in 9:
		if not eligible.has(order[i]) or order.count(order[i])!=1: return "检查重复或未登记的先发"
		if roles[i] not in POS or roles.count(roles[i])!=1: return "九个守位必须各一人"
		if battery and roles[i] in ["P","C"] and penalty(player(order[i]),roles[i])==18:
			return role_name(roles[i])+"必须由适任球员担任"
	return ""

func best_line(eligible: Array, preferred := 0) -> Array:
	var result := []
	for role in State.DEFAULT_DEFENSE[1]:
		result.append(0)
	for role in POS:
		var best := -INF
		var candidate := 0
		for uid in eligible:
			if result.has(uid): continue
			var p := player(uid)
			if role in ["P","C"] and penalty(p,role)==18: continue
			var points: float = (p.control+p.spin if role=="P" else p.contact+p.field+p.speed*.2)-penalty(p,role)*4-p.fatigue*.42
			if role=="P" and preferred==uid: points += 500
			if points>best:
				best = points
				candidate = uid
		result[State.DEFAULT_DEFENSE[1].find(role)] = candidate
	return result

func auto_line(eligible: Array, preferred := 0) -> bool:
	var result := best_line(eligible,preferred)
	if result.has(0): return false
	d.order = result
	d.roles = State.DEFAULT_DEFENSE[1].duplicate()
	return true

func register(uid: int) -> String:
	if uid not in d.members: return "只能登记在队球员"
	if d.registered.has(uid):
		if d.order.has(uid): return "请先在排阵页换下先发"
		d.registered.erase(uid)
	elif d.registered.size()>=16: return "请先取消一名替补的登记"
	else: d.registered.append(uid)
	return ""

static func threshold(value: int) -> int:
	return 30+2*maxi(0,value-60)

static func award(row: Dictionary, key: String, amount: int) -> void:
	if row[key]>=row.cap[key]: return
	row.xp[key] += amount
	while row[key]<row.cap[key] and row.xp[key]>=threshold(row[key]):
		row.xp[key] -= threshold(row[key])
		row[key] += 1
	if row[key]>=row.cap[key]: row.xp[key] = 0

func plan_type(slot: int, kind: int) -> String:
	if slot not in range(3) or kind not in range(10) or d.training[slot].type==10: return "本时段已用于追加考察"
	var group: Dictionary = d.training[slot]
	if kind!=9:
		for uid in group.ids:
			if workload(uid,slot)>=2: return player(uid).name+" 已有两次训练"
			if player(uid)[STATS[kind]]>=player(uid).cap[STATS[kind]]: return "组内有人达到上限，请先移出"
	group.type = kind
	return ""

func workload(uid: int, skip := -1) -> int:
	var amount := 0
	for i in 3:
		if i!=skip and d.training[i].type<9 and d.training[i].ids.has(uid): amount += 1
	return amount

func toggle_training(slot: int, uid: int) -> String:
	if slot not in range(3) or uid not in d.members: return "请选择在队球员"
	var group: Dictionary = d.training[slot]
	if group.type==10: return "本时段已用于考察"
	if uid in group.ids:
		group.ids.erase(uid)
		return ""
	if group.ids.size()>=6: return "同一时段上限六人"
	if group.type<9:
		if workload(uid)>=2: return "每人每回合最多训练两次"
		var stat: String = STATS[group.type]
		if player(uid)[stat]>=player(uid).cap[stat]: return "这项能力已到个人上限"
	group.ids.append(uid)
	return ""

func training_bonus(uid: int) -> int:
	if not d.bonus.has(uid) or d.phase!="plan": return -1
	for group in d.training:
		if uid in group.ids and group.type==d.bonus[uid].type: return group.type
	return -1

func preview(uid: int) -> Dictionary:
	var bonus := training_bonus(uid)
	var copy := player(uid).duplicate(true)
	for group in d.training:
		if not group.ids.has(uid): continue
		if group.type<9:
			award(copy,STATS[group.type],XP[group.type]+(10 if group.type==bonus else 0))
			if group.type==bonus: bonus = -1
		copy.fatigue = clampi(copy.fatigue+LOAD[group.type],0,100)
	return copy
