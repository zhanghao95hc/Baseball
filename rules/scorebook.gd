## C6. Write once, only after the umpire commits. No future strategy or RNG here.
extends RefCounted
const EMPTY := {"R":0,"H":0,"BB":0,"K":0,"PA":0,"AB":0,"HR":0,"RBI":0,"SH":0,"SF":0,"P":0}
var teams := [EMPTY.duplicate(),EMPTY.duplicate()]
var people := {}
var _entries := []

func _init(initial_score: Array) -> void:
	for side in 2:
		teams[side].R = initial_score[side]

func _add(team: int, uid: int, stat: String, amount := 1) -> void:
	if not people.has(uid):
		people[uid] = EMPTY.duplicate()
	teams[team][stat] += amount
	people[uid][stat] += amount

static func average(row: Dictionary) -> String:
	return "—" if row.AB==0 else "%.3f"%(float(row.H)/row.AB)

func write(packet: Dictionary, before: Dictionary, after: Dictionary, result: Dictionary) -> void:
	var side: int = before.side
	var batter: int = before.batter
	_add(1-side,before.pitcher,"P")
	for uid in result.scorers:
		_add(side,uid,"R")
	if result.completed:
		_add(side,batter,"PA")
		if result.call=="walk":
			_add(side,batter,"BB")
		elif result.sac_bunt:
			_add(side,batter,"SH")
		elif result.sac_fly:
			_add(side,batter,"SF")
		else:
			_add(side,batter,"AB")
		if result.call=="strikeout":
			_add(side,batter,"K")
		if result.hit:
			_add(side,batter,"H")
		if result.call=="home_run":
			_add(side,batter,"HR")
		_add(side,batter,"RBI",result.rbi)
	var entry := {"id":packet.id,"plate":before.plate,"pitch":packet.number,"side":side,
		"pitcher":before.pitcher,"batter":batter,"pitcher_name":packet.pitcher_name,
		"batter_name":packet.batter_name,"kind":packet.kind,"speed":packet.speed,
		"location":packet.get("location",result.plate_point),"action":packet.action,
		"call":result.call,"reason":result.reason,"walkoff":result.walkoff,
		"before":before,"after":after,"outs":result.outs,"scorers":result.scorers,
		"hit":result.hit,"choice":result.choice,"rbi":result.rbi,
		"sac_bunt":result.sac_bunt,"sac_fly":result.sac_fly}
	_entries.append(entry.duplicate(true))

func latest() -> Dictionary:
	return _entries.back().duplicate(true) if _entries.size() else {}

func history(plate := 0, pitcher := 0) -> Array:
	var rows := []
	for entry in _entries:
		if (plate==0 or entry.plate==plate) and (pitcher==0 or entry.pitcher==pitcher):
			rows.append(entry.duplicate(true))
	return rows

# Recent calls at the current batting turn only. Do not carry over a
# tailed-off plate appearance after a steal ends the previous half.
func recent(plate: int, side: int, inning: int, limit := 3) -> Array:
	var rows := []
	for index in range(_entries.size()-1,-1,-1):
		var e: Dictionary = _entries[index]
		if rows.size()>=limit or e.plate!=plate or e.side!=side or e.before.inning!=inning:
			break
		rows.push_front(e.duplicate(true))
	return rows

func turning_point() -> Dictionary:
	if _entries.is_empty():
		return {}
	var last: Dictionary = _entries[-1]
	var winner: int = last.after.winner
	var chosen := last
	var priority := 0
	for entry in _entries:
		var a: Array = entry.before.score
		var b: Array = entry.after.score
		var rank := 0
		if entry.walkoff:
			rank = 3
		elif winner>=0 and a[winner]<=a[1-winner] and b[winner]>b[1-winner]:
			rank = 2
		elif (a[0]!=a[1] and b[0]==b[1]) or (entry.before.bases[2]!=0 and not entry.outs.is_empty() and entry.scorers.is_empty()):
			rank = 1
		if rank>0 and rank>=priority:
			chosen = entry
			priority = rank
	var point := chosen.duplicate(true)
	point.tip = "zone" if chosen.call in ["strikeout","walk","ball"] else "timing" if chosen.hit else "advance"
	return point
