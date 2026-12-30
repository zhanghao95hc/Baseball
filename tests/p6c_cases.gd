## Isolated F4 dialogue fixtures. Never loaded by the playable campaign.
extends RefCounted
const Year = preload("res://career/year.gd")
const Facts = preload("res://career/story_facts.gd")

static func start() -> Year:
	var y := Year.new()
	y.start(2440)
	y.finish_recruit()
	return y

static func make(y: Year, win: bool) -> Dictionary:
	var d := y.d
	var count := 9 if y.official(d.turn) else 3
	var score := [int(not win),int(win)]
	var lines := []
	for i in count: lines.append([0,0])
	lines[-1] = score.duplicate()
	var roster := {}
	for i in 9: roster[d.order[i]] = d.roles[i]
	var teams := []
	for i in 2: teams.append({"R":score[i],"BB":0,"H":score[i],"K":1})
	var moment := {"game":y.season_id(),"pitch":70,"inning":count,"batter":"样例","pitcher":"样例",
		"involved":d.order.duplicate(),"call":"fair","runs":1}
	var dots := []
	if roster.get(19)=="P":
		dots.append({"pitch":61,"id":19,"kind":0,"pitcher":"林川","batter":"样例","call":"ball","pos":Vector3(.31,.7,-.4318)})
	return {"id":y.season_id(),"finished":true,"winner":int(win),"score":score,"hits":score[1],"strikeouts":1,
		"teams":teams,"people":{},"lines":lines,"changes":[],"moment":moment,"appearances":roster,"total":70,
		"facts":Facts.new().facts,"film":{},"opposition":y.scout_report(d.turn),"last_pitches":dots}

static func season(won: bool, bench := false, reserve_catcher := false) -> Year:
	var y := start()
	if bench:
		y.d.rotation = [20,21]
		y.set_starter(20)
	else: y.d.rotation = [19]
	if reserve_catcher: y.d.order[2] = 22
	for i in range(1,15):
		var result := y.train_and_advance()
		assert(result=="")
		if y.d.phase!="play": continue
		var receipt := make(y,won)
		var accepted := y.accept_game(receipt)
		assert(accepted)
		var next := y.advance_report()
		assert(next)
		if not won and i==7: break
	return y

static func locate(y: Year, code: String) -> int:
	for i in y.d.events.size():
		if y.d.events[i].code==code: return i
	return -1
