## C1/C5. Away is side 0. Base indices 1..3 are stored at offsets 0..2.
extends RefCounted
const POSITIONS := ["P","C","1B","2B","3B","SS","LF","CF","RF"]
const DEFAULT_NAMES := [
	["速水","结城","朝仓","桐谷","六原","黑崎","守屋","小森","千叶"],
	["风间","灯里","白石","夏野","真帆","古桥","南","岩濑","林川"]]
const DEFAULT_DEFENSE := [
	["SS","CF","3B","1B","LF","P","C","2B","RF"],
	["CF","2B","C","1B","RF","3B","SS","LF","P"]]

var game_id: String
var innings: int
var elimination: bool
var teams := ["白岬","青汐"]
var order := [[],[]]
var players := {}
var inning := 1
var side := 0
var cursor := [0,0]
var balls := 0
var strikes := 0
var outs := 0
var bases := [0,0,0]
var score := [0,0]
# null = half has not started. -1 = final bottom skipped, displayed as ×.
var lines := [[0,null]]
var pitch_count := [0,0]
var stamina := [90.4,110.8]
var focus := [2,2]
var version := 0
var plate := 1
var finished := false
var winner := -1

func _init(id := "", length := 3, must_decide := false) -> void:
	game_id = id if not id.is_empty() else "match-%d-%d"%[Time.get_ticks_usec(),get_instance_id()]
	innings = length
	elimination = must_decide
	for team in 2:
		for n in 9:
			var uid := team*10+n+1
			order[team].append(uid)
			players[uid] = {"name":DEFAULT_NAMES[team][n],"position":DEFAULT_DEFENSE[team][n]}

func fielder(position: String) -> int:
	for uid in order[1-side]:
		if players[uid].position == position:
			return uid
	return 0

func batter() -> int:
	return order[side][cursor[side]]

func validation_error() -> String:
	if game_id.is_empty() or innings not in [3,9] or side not in [0,1] or inning<1:
		return "invalid_format"
	if order.size()!=2 or cursor.size()!=2 or bases.size()!=3:
		return "invalid_lineup"
	var ids := {}
	for team in 2:
		if order[team].size()!=9 or cursor[team] not in range(9):
			return "invalid_order"
		var seen := {}
		for uid in order[team]:
			if typeof(uid)!=TYPE_INT or uid<=0 or ids.has(uid) or not players.has(uid):
				return "invalid_player"
			ids[uid] = true
			var pos: String = players[uid].get("position","")
			if pos not in POSITIONS or seen.has(pos):
				return "invalid_defense"
			seen[pos] = true
	if balls not in range(4) or strikes not in range(3) or outs<0 or outs>(3 if finished else 2):
		return "invalid_count"
	var runners := {}
	for uid in bases:
		if uid==0:
			continue
		if runners.has(uid) or uid not in order[side] or (not finished and uid==batter()):
			return "illegal_bases"
		runners[uid] = true
	if lines.size()!=inning:
		return "invalid_line_score"
	var sums := [0,0]
	for line in lines:
		if line.size()!=2:
			return "invalid_line_score"
		for team in 2:
			if line[team]!=null:
				sums[team] += maxi(line[team],0)
	if sums!=score or (not finished and lines[-1][side]==null):
		return "invalid_line_score"
	return ""

func snapshot() -> Dictionary:
	return {"game_id":game_id,"innings":innings,"elimination":elimination,
		"inning":inning,"side":side,"cursor":cursor.duplicate(),"batter":batter(),
		"pitcher":fielder("P"),"balls":balls,"strikes":strikes,"outs":outs,
		"bases":bases.duplicate(),"score":score.duplicate(),"lines":lines.duplicate(true),
		"pitch_count":pitch_count.duplicate(),"stamina":stamina.duplicate(),"focus":focus.duplicate(),
		"version":version,"plate":plate,"finished":finished,"winner":winner}

func finish_play(result: Dictionary) -> void:
	var runs: int = result.scorers.size()
	score[side] += runs
	lines[-1][side] += runs
	bases = result.bases.duplicate()
	outs += result.outs.size()
	balls = result.balls
	strikes = result.strikes
	if result.completed:
		cursor[side] = (cursor[side]+1)%9
		plate += 1
		balls = 0
		strikes = 0
	version += 1
	if inning>=innings and side==1 and score[1]>score[0]:
		finished = true
	elif outs==3:
		if inning>=innings and side==0 and score[1]>score[0]:
			lines[-1][1] = -1
			finished = true
		elif inning>=innings and side==1 and (score[0]!=score[1] or not elimination):
			finished = true
		else:
			_switch_sides()
	if finished:
		winner = 0 if score[0]>score[1] else 1 if score[1]>score[0] else -1

func _switch_sides() -> void:
	balls = 0
	strikes = 0
	outs = 0
	bases = [0,0,0]
	side = 1-side
	if side==0:
		inning += 1
		lines.append([0,null])
		if innings==9 and inning in [4,7]:
			focus = [2,2]
	else:
		lines[-1][1] = 0
	if inning>innings:
		bases[1] = order[side][posmod(cursor[side]-1,9)]
