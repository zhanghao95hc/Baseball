## F6. A short-lived team. It shares player definitions and lineup rules
## with the school, but never opens a year or reads a career checkpoint.
extends "res://career/year.gd"

const CAPTAINS := [19,14,11]
const MOTTO := ["控住内角，先拿出局数。","给我一个得分的机会。","只差一步的球，我来追。"]
const PRIZES := {"bat":"打击教练","relief":"牛棚增援","video":"提前看录像","legs":"起跑训练","arm":"长传训练"}
const TRAIN := {"bat":"contact","legs":"speed","arm":"arm"}
const BONUS_NAME := {"bat":"击球","legs":"速度","arm":"臂力"}
const ROUTE := ["开幕战","分区赛","八强赛","半决赛","决赛"]
const CPU = preload("res://simulation/opponent.gd")
# Archive only completed runs. Their results and observed pitch counts
# form the record book. Neither skills nor a player dictionary travel on.
var history := []

func assemble(seed_value: int, skipper: int, archive: Array = []) -> void:
	assert(skipper in CAPTAINS and seed_value>0)
	history = archive.duplicate(true)
	populate(seed_value)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value+113*skipper
	# The other captains are unavailable. Fill vacancies by primary role.
	var chosen := [skipper]
	for role in State.DEFAULT_DEFENSE[1]:
		if role==player(skipper).main: continue
		var options := []
		for uid in d.members+d.pool:
			if uid not in CAPTAINS and uid not in [24,31,38] and player(uid).main==role:
				options.append(uid)
		chosen.append(options[rng.randi_range(0,options.size()-1)])
	for role in ["P","C"]:
		for uid in d.members:
			if uid not in chosen and uid not in CAPTAINS and player(uid).main==role:
				chosen.append(uid)
				break
	chosen.append(24)
	var lineup := []
	var players := {}
	var energy := {}
	for uid in chosen+[31,38]:
		var p := player(uid)
		p.fatigue = 0
		players[uid] = p
		if uid in chosen and p.main=="P": energy[uid] = stamina(p)
	for role in State.DEFAULT_DEFENSE[1]:
		for uid in chosen:
			if player(uid).main==role:
				lineup.append(uid)
				break
	var route := []
	rng.seed = seed_value+32187
	var region := range(7)
	var national := range(7,22)
	for n in 5:
		var draw: Array = region if n<2 else national
		var leg := []
		for j in (2 if n in [1,3] else 1):
			leg.append(draw.pop_at(rng.randi_range(0,draw.size()-1)))
		route.append(leg)
	d = {"seed":seed_value,"captain":skipper,"members":chosen,"players":players,"energy":energy,
		"order":lineup,"roles":State.DEFAULT_DEFENSE[1].duplicate(),"mode":1,"focus_id":skipper,
		"turn":1,"phase":"ready","pick":0,"route":route,"games":[],"claims":[],"offers":[],"video":{},
		"serial":1}
	assert(chosen.size()==12 and valid_line(lineup,d.roles,chosen)=="")

func event() -> String:
	return "第 %d 站  /  "%d.turn+ROUTE[d.turn-1]

func season_id() -> String:
	return "tour-%d-%d-%d-%d"%[d.seed,d.captain,d.turn,rival()]

func unlocked() -> Array:
	return [GIFTS[d.captain]]

func choices() -> Array:
	return d.route[d.turn-1]

func rival() -> int:
	return choices()[d.pick]

func scout_report(_turn: int) -> Dictionary:
	return opposition(rival(),0)

func opposition(index: int, _n: int) -> Dictionary:
	var report := Rivals.report(index,1)
	report.conserve = false
	return report

static func style(report: Dictionary) -> String:
	for p in report.rows:
		if p.main=="P" and p.endurance>=74: return "耐力"
	return "快腿" if report.rows[0].speed+report.rows[1].speed>=151 else "抢攻"

func reliever() -> int:
	return 31 if 31 not in d.members else 38

func bench() -> Array:
	return d.members.filter(func(uid): return uid not in d.order)

func count_of(key: String) -> int:
	return d.claims.filter(func(x): return x.key==key).size()

func targets(key: String) -> Array:
	if key=="video": return [0]
	if key=="relief":
		return bench().filter(func(uid): return player(uid).main!="P" and uid!=d.captain)
	var stat: String = TRAIN[key]
	return d.members.filter(func(uid): return player(uid)[stat]<player(uid).cap[stat])

func _draw_prizes() -> Array:
	var bag := []
	for key in PRIZES:
		if count_of(key)<2 and targets(key).size()>0: bag.append(key)
	var rng := RandomNumberGenerator.new()
	rng.seed = d.seed+9029*d.turn+187*d.captain
	var offers := []
	while offers.size()<3: offers.append(bag.pop_at(rng.randi_range(0,bag.size()-1)))
	return offers

func catalogue() -> Array:
	var rows := []
	for old in history: rows.append_array(old.results)
	if d.phase!="finished": rows.append_array(d.games)
	return rows

func records_for(index: int) -> Dictionary:
	var stats := {"games":0,"wins":0,"counts":[0,0,0,0,0,0,0]}
	for game in catalogue():
		if game.rival!=index: continue
		stats.games += 1
		stats.wins += int(game.won)
		for kind in 7: stats.counts[kind]+=game.counts[kind]
	return stats

func _film(index: int) -> Dictionary:
	# Reuse the opponent's actual pitches in previous games where available.
	# A new school's sample comes from an independent preseason AI session.
	var counts: Array = records_for(index).counts
	if counts.max()>0: return {"source":"历次交手","counts":counts}
	var info := opposition(index,1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 399803+index
	var cpu := CPU.new()
	for j in 36:
		var plan := cpu.plan(j%4,j%3,info.pitches,j%2==0,j%5<2,rng)
		counts[plan.kind]+=1
		cpu.remember(plan.kind,plan.target,j%2==0,j%3==1,0.)
	return {"source":"季前模拟练投","counts":counts}

func lock_line(ids: Array, positions: Array) -> bool:
	if d.phase!="ready" or valid_line(ids,positions,d.members)!="": return false
	d.order = ids.duplicate()
	d.roles = positions.duplicate()
	d.serial+=1
	return true

func settle(result: Dictionary) -> bool:
	if d.phase!="ready" or result.get("id")!=season_id() or result.get("finished")!=true: return false
	if result.get("order")!=d.order or result.get("roles")!=d.roles: return false
	if result.get("rival")!=rival() or not result.get("score") is Array or result.score.size()!=2: return false
	var score: Array = result.score
	if not score.all(func(v): return v is int and v>=0) or score[0]==score[1] or result.get("won")!=(score[1]>score[0]): return false
	if not result.get("lines") is Array or result.lines.size()<3 or not result.get("rest") is Dictionary: return false
	var sums := [0,0]
	for i in result.lines.size():
		var pair = result.lines[i]
		if not pair is Array or pair.size()!=2: return false
		for side in 2:
			if not pair[side] is int or pair[side]<0 and (pair[side]!=-1 or side==0 or i!=result.lines.size()-1 or not result.won): return false
			sums[side]+=maxi(pair[side],0)
		if i>=2 and i<result.lines.size()-1 and sums[0]!=sums[1]: return false
	if sums!=score or not result.get("total") is int or result.total<1: return false
	if not result.get("counts") is Array or result.counts.size()!=7 or not result.counts.all(func(c): return c is int and c>=0): return false
	if result.rest.size()!=d.energy.size(): return false
	var recovered := {}
	for uid in d.energy:
		var left = result.rest.get(uid)
		if not left is float or not is_finite(left) or left<0. or left>d.energy[uid]+.001: return false
		var top := stamina(player(uid))
		recovered[uid] = minf(top,left+.4*top)
	d.energy = recovered
	d.games.append(result.duplicate(true))
	d.video = {}
	if not result.won or d.turn==5:
		d.phase = "finished"
		var results := []
		for game in d.games:
			results.append({"rival":game.rival,"score":game.score.duplicate(),"won":game.won,
				"counts":game.counts.duplicate(),"innings":game.lines.size()})
		history.append({"seed":d.seed,"captain":d.captain,"wins":d.turn if result.won else d.turn-1,"results":results})
	else:
		d.phase = "reward"
		d.offers = _draw_prizes()
	d.serial+=1
	return true

func claim(station: int, key: String, target: int) -> bool:
	if d.phase!="reward" or station!=d.turn or key not in d.offers or count_of(key)>=2 or target not in targets(key): return false
	var claim_info := {"key":key,"target":target,"station":station,"offers":d.offers.duplicate()}
	if key=="relief":
		var uid := reliever()
		var changed: Array = d.members.duplicate()
		changed[changed.find(target)] = uid
		if changed.count(uid)!=1 or valid_line(d.order,d.roles,changed)!="": return false
		d.members = changed
		if d.focus_id==target: d.focus_id = uid
		d.energy[uid] = stamina(player(uid))
		claim_info["incoming"] = uid
	elif key=="video":
		for index in d.route[d.turn]: d.video[index] = _film(index)
	else:
		var stat: String = TRAIN[key]
		var p := player(target)
		p[stat] = mini(p.cap[stat],p[stat]+6)
	d.claims.append(claim_info)
	d.offers = []
	d.pick = 0
	d.turn+=1
	d.phase = "ready"
	d.serial+=1
	return true
