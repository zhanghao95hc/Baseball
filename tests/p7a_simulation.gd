## B2, B3, C6, G1, H2. Reuse physical input fixtures, never the outcome.
extends "res://tests/p5_simulation.gd"
const Report = preload("res://simulation/batting_review.gd")
const OUT := "res://.p7a-captures/"

func _game(team: int, side: int, features: bool) -> void:
	var q := M.new(M.STANCE,1.2)
	q.setup(team,side,{"auto":true,"features":features},240031+53*(team*2+side))
	var s := q.match_state
	while not s.finished and s.version<260:
		if s.version: q.ready_pitch()
		var last := q.ump.book.recent(s.plate,s.side,s.inning)
		var known := q.ump.book.history(s.plate).filter(func(e): return e.side==s.side and e.before.inning==s.inning)
		check(last==known.slice(maxi(0,known.size()-3)),"current PA tail %d"%s.version)
		if last.size():
			last.back().before.balls = 99
			check(q.ump.book.latest().before.balls!=99,"card copy")
		q.batting = true
		q.start()
		q.batting = false
		q.prior = q.brain.anticipate()
		q.t = .2
		finish(q)
		if errors.size(): return
	check(s.finished,"legal finish")
	var before := snapshot(q)
	var model := Report.new(q.ump.book,q.recorded,q.player_side)
	check(model.side==q.player_side and model.rows[0].size()+model.rows[1].size()==s.version,"default team and count")
	for index in 2:
		model.side = index
		var list: Array = model.rows[index]
		var line: Dictionary = model.summary[index]
		var official: Dictionary = q.ump.book.teams[index]
		check(line.hits==official.H and line.pa==official.PA and line.ab==official.AB and list.size()==s.pitch_count[1-index],"C6 team totals")
		var contact := 0
		var offered := 0
		var high := 0
		for i in list.size():
			model.selection[index] = i
			var row := model.current()
			var e: Dictionary = row.entry
			var sample: Dictionary = q.recorded[e.pitch-1]
			check(sample.tape.id==e.id and sample.pitch.actual==e.location and row.swing==sample.tape.swing,"original clip %d"%e.pitch)
			check(e.side==index and row.first<=i and list[row.first].entry.plate==e.plate,"PA grouping")
			check(Report.advice(row)!="" and Report.timing(row.swing)!="","usable coach line")
			contact += int(row.swing.hit)
			offered += int(e.action!="take")
			high += int(row.swing.hit and row.swing.elevation>=35)
			model.move(1)
			model.move(-1)
			check(model.selection[index]==i,"pitch wraps")
			model.move(1,true)
			check(model.current().first==model.selection[index] and model.current().entry.plate!=e.plate,"advance PA")
			model.move(-1,true)
			check(model.selection[index]==row.first,"back to first pitch")
		check(line.contact==contact and line.offered==offered and line.high==high,"swing breakdown")
	check(snapshot(q)==before,"review leaves teams, ledger and streams untouched")
	evidence["%d-%d"%[team,side]] = {"features":features,"pitches":s.version,"scores":s.score}

func _edges() -> void:
	var caught := steal(14)
	var state := caught.match_state
	check(state.side==1 and caught.ump.book.latest().plate==state.plate,"third out leaves PA open")
	check(caught.ump.book.recent(state.plate,state.side,state.inning).is_empty(),"new half has no leaked pitch")
	check(caught.ump.book.recent(state.plate,0,state.inning+1).is_empty(),"retained batter has no stale pitch")
	var model := Report.new(caught.ump.book,caught.recorded,0)
	check(model.summary[0].average=="—" and model.summary[0].pa==0 and model.summary[0].offered==0,"no synthetic AB or swing")
	model.move(1,true)
	check(model.current().entry.pitch==1 and Report.out_note(model.current().entry).contains("跑者"),"single turn caught steal")
	var w := M.Swing.new()
	var item := {"entry":{"before":{"strikes":2},"call":"strikeout"},"inside":true,"swing":w}
	check(Report.advice(item).contains("两好"),"called third")
	item.inside = false
	check(Report.advice(item).contains("选球"),"take outside")
	w.evaluate(M.Swing.NORMAL,.4,Vector3.ZERO,.66,Vector3.ZERO,35.)
	check(Report.timing(w).begins_with("早") and Report.advice(item).contains("放过"),"missed chase")
	item.inside = true
	check(Report.advice(item).contains("早"),"early")
	w.evaluate(M.Swing.POWER,.58,Vector3.ZERO,.66,Vector3.ZERO,35.)
	check(Report.timing(w).begins_with("晚") and Report.advice(item).contains("晚"),"late")
	w.evaluate(M.Swing.BUNT,.591,Vector3.ZERO,.66,Vector3.ZERO,35.)
	check(not w.hit and Report.advice(item).contains("90"),"late bunt")
	w.evaluate(M.Swing.BUNT,.52,Vector3.ZERO,.66,Vector3.ZERO,35.)
	check(w.hit and Report.advice(item).contains("短打界外"),"bunt strikeout")
	item.entry.call = "foul"
	w.evaluate(M.Swing.NORMAL,.515,Vector3.ZERO,.66,Vector3.ZERO,35.)
	check(w.hit and Report.advice(item).contains("仍是两好"),"two strike foul")
	item.entry.call = "catch"
	w.evaluate(M.Swing.POWER,.485,Vector3.ZERO,.66,Vector3.UP*.04,35.)
	check(w.elevation>=35 and Report.advice(item).contains("抬高准星"),"popup advice")
	w.evaluate(M.Swing.POWER,.485,Vector3.ZERO,.66,Vector3.DOWN*.04,35.)
	check(w.elevation<0 and Report.advice(item).contains("下移准星"),"grounder advice")

func _initialize() -> void:
	_edges()
	for team in 2:
		for side in 2:
			_game(team,side,team==side)
	var result := JSON.stringify({"checks":checks,"errors":errors,"games":evidence,"engine":Engine.get_version_info().string})
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var file := FileAccess.open(OUT+"simulation.json",FileAccess.WRITE)
	file.store_line(result)
	file.close()
	print("P7A_TEST ",result)
	quit(0 if errors.is_empty() else 1)
