## Soak the rules with deterministic event packets. No player AI or game balance inference.
extends SceneTree
const State = preload("res://rules/match_state.gd")
const U = preload("res://rules/umpire.gd")
const X = preload("res://rules/examples.gd")
const E = preload("res://rules/events.gd")
const BASE_SEED := 621000
const GAMES := 1000
var totals := {"games":0,"pitches":0,"completed_pa":0,"runs":0,"double_submissions":0,
	"walkoffs":0,"skipped_bottom":0,"ties":0,"max_pitches":0}
var failures := []
var samples := []

func _initialize() -> void:
	for i in GAMES:
		var id := i+BASE_SEED
		var result := series(id)
		if not result.is_empty():
			failures.append(result)
		if failures.size()>5:
			break
	var report := {"first_seed":BASE_SEED,"engine":Engine.get_version_info().string,
		"totals":totals,"failures":failures,"games":samples}
	if "--record" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.p2-captures"))
		var f := FileAccess.open("res://.p2-captures/series.json",FileAccess.WRITE)
		f.store_line(JSON.stringify(report))
	print("P2 SERIES ",JSON.stringify(totals)," failures ",failures)
	quit(int(not failures.is_empty() or totals.games!=GAMES))

func events(s: State, rng: RandomNumberGenerator) -> Dictionary:
	var roll := rng.randi_range(0,99)
	if roll<32:
		return X.pitch([X.plate(.3)],"take")
	if roll<50:
		return X.pitch([X.plate(.08)],"take")
	if roll<61:
		return X.pitch([X.plate(.32)],"power")
	if roll<70:
		return X.pitch(X.foul(),"bunt" if roll==69 else "normal")
	if roll<81:
		return X.pitch([X.hit(),X.glove(2.4,s.fielder("LF")),X.settled(3.1)])
	if roll<88:
		var f := s.fielder("1B")
		return X.pitch([X.hit(),X.ground(),X.glove(2,f),E.at(2.15,"step",f,1),X.settled(3)])
	if roll<96:
		var batch := [X.hit(),X.ground(),X.glove(2.3,s.fielder("CF"))]
		for i in range(2,-1,-1):
			if s.bases[i]!=0:
				batch.append(E.at(3.8-.2*i,"arrive",s.bases[i],i+2))
		batch.append(E.at(4.1,"arrive",s.batter(),1))
		batch.append(X.settled(4.8))
		return X.pitch(batch)
	if roll<98:
		return X.inputs(15)[0]
	return X.pitch([X.hit(28),X.ball_out()],"power")

func series(id: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = id
	var s := State.new("series-%d"%id)
	var u := U.new(s)
	var r := {}
	var pa := [0,0]
	while not s.finished and s.version<400:
		var offense := s.side
		var spec := events(s,rng)
		var ticket := u.ticket(spec.action,{"speed":140/3.6,"cost":2.0,"streams":{"test":rng.state}})
		r = u.submit(ticket,spec.events)
		if r.status!="committed":
			return {"seed":id,"pitch":s.version+1,"error":r.status}
		pa[offense] += int(r.completed)
		var error := s.validation_error()
		if error!="" or s.cursor[offense]!=pa[offense]%9 or s.version!=s.pitch_count[0]+s.pitch_count[1]:
			return {"seed":id,"pitch":s.version,"error":error if error!="" else "order_or_pitches"}
		if s.version%11==0:
			var frozen := s.snapshot()
			var duplicate := u.submit(ticket,spec.events)
			if not duplicate.get("duplicate_submission",false) or s.snapshot()!=frozen:
				return {"seed":id,"pitch":s.version,"error":"duplicate"}
			totals.double_submissions += 1
	if not s.finished or s.inning!=3 or s.plate!=1+pa[0]+pa[1]:
		return {"seed":id,"error":"end"}
	var history := u.book.history()
	if history.size()!=s.version or u.book.turning_point().is_empty():
		return {"seed":id,"error":"history"}
	for team in 2:
		var stats: Dictionary = u.book.teams[team]
		if stats.R!=s.score[team] or stats.P!=s.pitch_count[team] or stats.PA!=pa[team] or stats.H>stats.AB:
			return {"seed":id,"error":"statistics"}
	totals.games += 1
	totals.ties += int(s.winner==-1)
	totals.pitches += s.version
	totals.runs += s.score[0]+s.score[1]
	totals.completed_pa += pa[0]+pa[1]
	totals.walkoffs += int(r.walkoff)
	totals.skipped_bottom += int(s.lines[-1][1]==-1)
	totals.max_pitches = maxi(totals.max_pitches,s.version)
	samples.append([id,s.score[0],s.score[1],s.version,pa[0],pa[1]])
	return {}
