## D1–D5 / E1. No scene tree dependencies, no preselected verdicts.
extends SceneTree
const Duel = preload("res://simulation/duel.gd")
const AI = Duel.AI
const F = Duel.F
const D = Duel.Live.D
const S = Duel.Swing
const START := Vector3(.48,1.797,-16.7984)
const DT := 1.0/120
var checks := 0
var errors := []
var report := {}

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)

func sample(k: int, point: Vector3) -> Duel.Pitch:
	var pitch := Duel.Pitch.new()
	pitch.planned = point
	pitch.kind = k
	pitch._fit(START,1)
	return pitch

func t07() -> void:
	var logs := []
	for variant in 3:
		var d := Duel.new(START,1.2)
		d.reset(3,false,412)
		d.kind = 0
		d.locked = F.TARGET
		d.power = .9
		d.reading = .35
		d.throw_ball()
		if variant>0:
			d.pitch.planned = Vector3(-.50,1.54,F.FRONT)
		if variant>1:
			d.pitch.roll_seed = 9048321
			d.pitch.kind = 4
			d.pitch.actual = F.TARGET+Vector3.ONE
			d.pitch.contact = Vector3(-.35,.32,F.CONTACT)
			d.pitch.contact_time += .15
			d.aim = F.TARGET+Vector3.UP*.1
			for i in range(12,d.pitch.samples.size()):
				d.pitch.samples[i] += Vector3(1,2,3)
		while d.t<.19:
			d.advance(DT)
		check(d.decision_log.is_empty(),"T07 latency")
		while d.t<.239:
			d.advance(DT)
		check(d.decision_log.size()==1,"T07 one observation")
		if d.decision_log.is_empty():
			continue
		var log: Dictionary = d.decision_log.front()
		check(log.observed.size()==12 and (log.observed.size()-1)*DT<=d.t-.135,"T07 prefix cutoff")
		logs.append(log)
	check(logs.size()==3 and logs[0]==logs[1] and logs[1]==logs[2],"T07 equal priors, measurements and choices")
	if logs.size()==3:
		var snap: Dictionary = logs[0]
		var plain := []
		for v in snap.observed:
			plain.append([v.x,v.y,v.z])
		report.T07 = {"variants":logs.size(),"latency":snap.prior.latency,"visible_prefix":plain,
			"prior":snap.prior,"decision":snap.decision,"equal":logs[0]==logs[1] and logs[1]==logs[2]}

func t08() -> void:
	var b := AI.new()
	var fast := sample(0,Vector3(.16,.88,F.FRONT))
	var slow := sample(2,Vector3(-.16,.78,F.FRONT))
	var previous := slow.samples.slice(0,12)
	var base := b.read(previous,b.anticipate(),false,0)
	var weights := [b.weights().fast2]
	for i in 3:
		b.remember(0,fast.actual,false,false,0)
		weights.append(b.weights().fast2)
	var before := b.anticipate()
	var fooled := b.read(previous,before,false,0)
	b.remember(2,slow.actual,false,true,(fooled.t0-slow.contact_time)*1000)
	weights.append(b.weights().fast2)
	check(weights==[1.0,2.0,4.5,6.0,4.0],"T08 repeat and reset")
	check(before.expected=="fast2" and b.weights().slow0==2,"T08 columns")
	check(fooled.swings and fooled.t0<base.t0-.025 and fooled.t0<slow.contact_time-.030,"T08 fooled into offering early")
	check(AI.group(5,-.18,true)=="fast2" and AI.group(6,.13,true)=="slow0","left handed lanes")
	report.T08 = {"outside_weights":weights,"visible_samples":previous.size(),"actual_seconds":slow.contact_time,
		"fresh_seconds":base.t0,"after_three_seconds":fooled.t0,"decision":fooled.reason}
	for i in 20:
		b.remember(1,F.TARGET,false,false,0)
	check(b.memory.size()==12 and is_equal_approx(b.weights().side1,12.0),"12 pitches, half life four")
	var ai := AI.new()
	check(ai.intent(0,0).odds==Vector3(.6,.3,.1),"first pitch")
	check(ai.intent(3,2).odds==Vector3(.8,.2,0),"3-2 priority")
	check(ai.intent(1,2).odds==Vector3(.2,.35,.45),"two strikes")
	var r := RandomNumberGenerator.new()
	r.seed = 420
	for i in 2:
		ai.remember(0,Vector3(.19,.30,F.FRONT),false,true,-16)
	check(is_equal_approx(ai.intent(1,2).odds.z,.55) and ai.intent(1,2).chase_zone=="low","bait after chasing low")
	for i in 80:
		var choice := ai.plan(1,2,[0,3,4],false,true,r)
		check(choice.kind in [0,3,4] and AI.group(choice.kind,choice.target.x,false)!="fast2","avoid third repeated combination")
	for i in 2:
		ai.remember(2,F.TARGET,false,false,0)
	check(is_equal_approx(ai.intent(0,2).odds.z,.35),"two takes")

func formation() -> void:
	var s := Duel.State.new("positions")
	s.side = 1
	s.inning = 3
	s.cursor = [3,3]
	s.bases = [13,0,11]
	D.R.assign(s)
	var early := {"timing":-20.0,"swung":true}
	var field := D.new(s,[early,early])
	check(field.men.size()==9 and field.men[2].pos.x==-3,"early shift right-handed")
	check(is_equal_approx(field.men[4].pos.distance_to(D.START["1B"]),3),"corners in three metres")
	check(is_equal_approx(field.men[1].top,8.464) and is_equal_approx(field.men[1].turn,.308),"E1 SS")
	s.cursor[1] = 4
	check(D.new(s,[early,early]).men[2].pos.x==3,"left handed shift")
	for uid in field.men:
		field.primary = uid
		field.intercept = field.men[uid].pos
		field._assign()
		var unique := {}
		for id in field.cover.slice(1):
			unique[id] = true
		check(unique.size()==4 and not unique.has(uid) and not unique.has(field.relay),"one duty per player")
		if uid==4:
			check(field.cover[1]==6,"P backs 1B")
		if uid==6:
			check(field.cover[1]==4,"1B stays")
		if uid==9:
			check(field.relay==8 and field.cover[2]==1,"RF cutoff")
	var man: Dictionary = field.men[4]
	var from: Vector3 = man.pos-Vector3.RIGHT*1.5+Vector3.UP*1.3
	check(field.sweep(from,from+Vector3.RIGHT*3,1).get("id",0)==4,"high speed sweep")
	check(field.sweep(from+Vector3.UP,from+Vector3.RIGHT*3+Vector3.UP,1).is_empty(),"above glove")

func play_case(index: int, delay: float, defend := 0) -> Duel:
	var d := Duel.new(START,1.2)
	d.reset(index,defend==0,42)
	d.start()
	var sent := false
	for i in 3400:
		d.advance(DT)
		if d.path and not sent:
			if defend:
				d.live.throws.choose(defend)
				sent = true
			elif delay<=0 or (d.live.acquired and d.live.now-d.live.first_touch>=delay):
				d.live.runners.select(3)
				d.live.runners.command(true,d.live.now)
				sent = true
		if d.state==Duel.REVIEW:
			break
	check(d.state==Duel.REVIEW and d.ruling.status=="committed","dead ball")
	check(d.ump.book.history().size()==2 and d.ruling.before.balls==1,"first pitch taken once")
	var events := []
	for e in d.live.trace:
		events.append([snappedf(e.time-d.live.start,.0001),e.type,e.actor,e.target])
	report.A4.append({"case":index,"delay":delay,"defense":defend,"events":events,"score":d.match_state.score,
		"outs":d.ruling.outs,"pending":d.ruling.pending,"scorers":d.ruling.scorers,"finished":d.match_state.finished})
	return d

func a4() -> void:
	report.A4 = []
	var timely := play_case(0,0)
	var late := play_case(0,.94)
	var dp := play_case(1,0)
	var hr := play_case(2,0)
	check(timely.pitch.samples==late.pitch.samples and dp.pitch.samples==hr.pitch.samples and timely.pitch.samples==hr.pitch.samples,"same second pitch")
	check(timely.match_state.score==[2,2] and not timely.match_state.finished and timely.ruling.sac_fly,"tie")
	check(timely.live.throws.logbook[0].via==8 and timely.live.throws.logbook[1].to==7,"RF relay to C")
	check(timely.ruling.outs[0].time<=timely.ruling.pending[0].left,"wait for first touch")
	check(late.match_state.score==[2,1] and late.match_state.finished and late.ruling.outs[-1].kind=="tag","tag ends game")
	check(dp.ruling.double_play and dp.ruling.pending[0].time<dp.ruling.outs[-1].time and dp.ruling.scorers.is_empty(),"earlier run cancelled")
	check(dp.live.throws.logbook[0].to==8 and dp.live.throws.logbook[1].to==4 and dp.match_state.finished,"6-4-3")
	check(hr.ruling.walkoff and hr.ruling.scorers.size()==3 and hr.match_state.score==[2,4],"walkoff scores all three")
	check(play_case(0,0,2).live.throws.logbook[0].base==2,"alternate base")
	check(play_case(0,0,4).live.throws.logbook[0].base==4,"manual throw home")
	timely.continue_free()
	check(timely.row.name=="真帆" and timely.brain.memory.size()==2,"continue with memory and next batter")
	timely.reset(3,true,42)
	check(timely.brain.memory.is_empty() and timely.match_state.version==0,"rematch resets AI")

func runners() -> void:
	var d := Duel.new(START,1.2)
	d.reset(1,true,11)
	var paths := d.live.runners
	paths.start()
	paths.release(.01,false)
	paths.select(1)
	paths.command(false,.02)
	check(paths.men[13].forced and not paths.message.is_empty(),"ignore forced retreat")
	paths.select(3)
	paths.command(true,.02)
	var events := []
	for i in range(3,48):
		paths.move(i*DT,0,events)
	paths.command(false,.40)
	var freeze: Vector3 = paths.men[11].pos
	paths.move(.60,0,events)
	check(paths.men[11].pos==freeze and is_equal_approx(paths.men[11].wait,.62),"turn lasts 220 ms")
	for i in range(75,220):
		paths.move(i*DT,0,events)
	check(paths.men[11].base==3 and not paths.men[11].away,"runner returned")
	check(not paths.select(2) and paths.selected==3,"origin remains fixed")

func watchdog() -> void:
	var d := Duel.new(START,1.2)
	d.reset(0,true,98)
	d.first = false
	d.ready_pitch()
	var initial := d.match_state.snapshot()
	var streams := d.streams.duplicate()
	d.start()
	var frozen := false
	for tick in 2800:
		d.advance(DT)
		if d.live.acquired and not frozen:
			frozen = true
			# A valid queued advance, but simulate a locomotion failure.
			d.live.runners.select(3)
			d.live.runners.men[11].wait = INF
			d.live.runners.command(true,d.live.now)
		if d.state==Duel.REVIEW:
			break
	check(d.ruling.status=="retry" and d.ump.diagnostics.size()==1,"watchdog sends stalled play for retry")
	check(d.match_state.snapshot()==initial and d.ump.book.history().is_empty(),"watchdog restores pre-pitch score and budget")
	d.start()
	check(d.streams==streams and d.state==Duel.READY,"retry stream state")

func variety() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 343
	var stat := {}
	for i in 240:
		var d := Duel.new(START,1.2)
		d.reset(0,i%2==0,444)
		d.first = false
		d.match_state.bases = [[13,0,11],[0,0,0],[13,12,11],[13,12,0],[0,12,11]][i%5]
		d.ready_pitch()
		d.start()
		# Stress the physics/rules boundary with launch conditions rather
		# than asserting a statistical distribution of match results.
		var hit := S.new()
		hit.mode = S.NORMAL if i%17 else S.BUNT
		hit.hit = true
		hit.exit_speed = rng.randf_range(4,47)
		hit.elevation = rng.randf_range(-38,65)
		hit.spray = rng.randf_range(-55,55)
		hit.rpm = rng.randf_range(-400,2400)
		d.swing = hit
		d._resolve()
		var play := d.live
		for k in 3300:
			if play.result.status!="live":
				break
			if k==5 and i%3==0:
				play.runners.command(true,play.now)
			if k==200 and i%9==0:
				play.runners.command(false,play.now)
			play.step()
		check(play.result.status=="committed" and d.match_state.version==1,"stress %d did not settle exactly once"%i)
		if play.result.status=="committed":
			var call: String = play.result.call
			stat[call] = stat.get(call,0)+1
			check(d.match_state.validation_error().is_empty(),"stress %d invalid lineup"%i)
	report.stress = stat

func _initialize() -> void:
	t07()
	t08()
	formation()
	runners()
	watchdog()
	a4()
	if not "--quick" in OS.get_cmdline_user_args():
		variety()
	report.checks = checks
	report.failures = errors
	if "--record" in OS.get_cmdline_user_args():
		var out := FileAccess.open("res://docs/p3/verification.json",FileAccess.WRITE)
		out.store_string(JSON.stringify(report,"  ")+"\n")
	print("P3_SIMULATION checks=",checks," errors=",errors," stress=",report.get("stress",{}))
	quit(0 if errors.is_empty() else 1)
