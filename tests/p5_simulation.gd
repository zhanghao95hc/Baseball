## P5. Physical pitch/runner/field outcomes use the production umpire.
extends SceneTree
const M = preload("res://simulation/showcase.gd")
const Records = preload("res://simulation/results.gd")
const Profile = preload("res://simulation/preferences.gd")
const DIR := "res://.p5-captures/"
const DT := 1./120.
var checks := 0
var errors := []
var evidence := {}

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)
		push_error(label)

func finish(q: M) -> void:
	for i in 3000:
		q.advance(DT)
		if q.settled>=0: break
	check(q.ruling.get("status")=="committed","commit "+str(q.chapter))
	check(q.match_state.validation_error()=="","legal roster and lines")

func hit(q: M, mode: int, late: float, height: float) -> void:
	q.move_cursor(q.pitch.contact-Vector3.UP*height)
	for i in 300:
		if q.t>=q.pitch.contact_time-M.Swing.LEAD[mode]+late: break
		q.advance(DT)
	q.attempt(mode)
	finish(q)

func situation(index: int) -> M:
	var q := M.new(M.STANCE,1.2)
	q.challenge(index,{})
	return q

func snapshot(q: M) -> Array:
	return [q.match_state.snapshot(),q.rng.state,q.chooser.state,q.sensor.state,
		q.brains[0].memory,q.brains[1].memory,q.talents.active,q.talents.remaining,q.talents.spent,
		q.talents.debut,q.talents.wind_used,q.commands,q.ability_log,q.ump.book.history()].duplicate(true)

func review(q: M) -> void:
	var original := snapshot(q)
	var tape := q.tape
	var events: Array = q.ump.record(q.ruling.id).events
	check(tape.events==events and tape.frames.size()>=2,"stored trajectory and events")
	var viewer := tape.viewer()
	for i in 21:
		var t := lerpf(tape.start,tape.end,posmod(i*7,13)/12.)
		tape.seek(viewer,t)
		check(viewer.live.ball.is_finite() and viewer.t==clampf(t,tape.start,tape.end),"T09 random access")
		check(snapshot(q)==original,"T09 read-only")
	check(q.ump.record(q.ruling.id).events==events,"T09 unchanged ledger")

func branches() -> void:
	for i in 5:
		var s := situation(i).match_state
		check(s.bases==M.Situations.BASES[i] and s.score==M.Situations.SCORES[i] and s.validation_error()=="","F5 start "+str(i))
	var one := situation(0)
	one.start()
	finish(one)
	check(one.result.get("pass",false) and one.match_state.score==[1,2],"F5 first pitch walk")
	var two := situation(1)
	check(two.awaken(1,"hero") and two.swing_effects(1).axes==1.12,"hero")
	check(two.swing_effects(2).drive==5.5 and not two.awaken(1,"hero"),"power and one use")
	two.start()
	hit(two,M.Swing.POWER,-.004,.0265)
	check(two.result.get("pass",false),"F5 bring him home")
	var last := situation(4)
	var s := last.match_state
	check(s.batter()==24 and s.pitch_count[0]==127 and s.stamina[0]==0 and s.balls==3 and s.strikes==2 and s.outs==2,"T10 initial")
	check(last.ai_cut=="ace" and last.talents.remaining[0]==3 and not last.can_steal(),"T10 starting charges")
	check(last.swing_effects(1).timing==8. and last.awaken(1,"summer") and last.swing_effects(1).timing==10.,"no stacking")
	last.start()
	finish(last)
	check(s.score==[4,3] and s.batter()==15 and s.bases==[24,13,12] and last.result.is_empty(),"T10 walk")
	check(not last.talents.debut and last.talents.active[1]=="" and last.talents.remaining[0]==2,"duration")
	var ball := last.pitch.samples.duplicate()
	last.challenge(4,{})
	check(last.match_state.pitch_count[0]==127 and last.match_state.bases==[13,12,11] and last.talents.debut and not last.talents.spent[1] and last.brain.memory.is_empty(),"T10 same object retry")
	last.start()
	check(last.pitch.samples==ball,"T10 seeded opening")
	hit(last,M.Swing.NORMAL,.070,.020)
	check(last.ruling.call=="foul" and last.match_state.strikes==2 and last.match_state.batter()==24 and last.match_state.bases==[13,12,11] and last.result.is_empty(),"T10 foul")
	var slam := situation(4)
	slam.start()
	hit(slam,M.Swing.POWER,-.004,.0265)
	check(slam.ruling.call=="home_run" and slam.match_state.score==[4,6] and slam.result.get("pass",false) and slam.tape.highlight=="再见球","T10 walkoff slam")
	evidence.slam = {"score":slam.match_state.score,"wall_m":slam.path.wall_height,"velocity":slam.swing.exit_speed,"frames":slam.tape.frames.size()}
	review(slam)
	var loss := situation(4)
	loss.start()
	hit(loss,M.Swing.NORMAL,-.132,.0)
	check(loss.ruling.call=="strikeout" and loss.match_state.score==[4,2] and not loss.result.get("pass",true),"T10 strikeout")
	var tie := situation(4)
	tie.start()
	hit(tie,M.Swing.POWER,0.,.013)
	check(tie.match_state.score==[4,4] and tie.result.is_empty(),"T10 two-run hit")
	for i in 3:
		tie.ready_pitch()
		tie.start()
		hit(tie,M.Swing.NORMAL,-.132,.0)
	check(tie.match_state.inning==10 and tie.match_state.side==0 and tie.match_state.fielder("LF")==24 and tie.result.is_empty(),"T10 extras")
	var duplicate := situation(4)
	duplicate.start()
	hit(duplicate,M.Swing.NORMAL,.070,.020)
	check(snapshot(last)==snapshot(duplicate),"T10 exact retry")
	review(last)
	last.ready_pitch()
	duplicate.ready_pitch()
	last.start()
	duplicate.start()
	check(last.pitch.samples==duplicate.pitch.samples,"T09 next pitch unchanged")

func steal(uid: int, count := [0,0], slot := 0) -> M:
	var q := M.new(M.STANCE,1.2)
	q.setup(1,0,{"features":true},247)
	var s := q.match_state
	s.cursor[0] = 5
	s.bases = [uid,0,0]
	s.outs = 2
	s.balls = count[0]
	s.strikes = count[1]
	q.ready_pitch()
	check(q.toggle_steal() and q.stealing,"arm steal")
	q.pitch.fixed(q.origin,slot)
	if s.balls==3:
		q.pitch.planned.y = .28
		q.pitch._fit(q.origin,1.)
	q._begin()
	check(not q.toggle_steal(),"no steal after start")
	finish(q)
	return q

func running() -> void:
	var quick := steal(11)
	check(quick.match_state.bases==[0,11,0] and quick.match_state.strikes==1 and quick.ruling.outs.is_empty(),"safe through tag window")
	var slow := steal(14)
	check(slow.ruling.outs.size()==1 and slow.ruling.outs[0].kind=="tag" and slow.match_state.cursor[0]==5 and slow.match_state.side==1 and slow.match_state.strikes==0,"caught stealing third out")
	check(steal(14,[0,0],6).match_state.bases==[0,14,0],"slow pitch changes outcome")
	var walk := steal(13,[3,0])
	check(walk.ruling.call=="walk" and not walk.live.steal_play and walk.match_state.bases==[16,13,0],"walk priority")
	var k := steal(13,[0,2])
	check(k.ruling.call=="strikeout" and not k.live.steal_play and k.match_state.cursor[0]==6,"strikeout priority")
	review(slow)
	var q := situation(1)
	q.match_state.strikes = 2
	q.ready_pitch()
	q.toggle_steal()
	q.start()
	hit(q,M.Swing.NORMAL,.065,.020)
	check(q.ruling.call=="foul" and q.match_state.bases==[13,0,11],"foul returns runner")

func fielding() -> void:
	for seed_value in [5,62]:
		var q := M.new(M.STANCE,1.2)
		q.challenge(2,{"strong":true},seed_value)
		q.select(0)
		q.start()
		q.press()
		q.press()
		for i in 1800:
			q.advance(DT)
			if q.prompt!="": break
		var jump: bool = seed_value==5
		check(q.prompt==("jump" if jump else "dive") and q.stretch() and not q.stretch(),"defense input")
		var f := q.live.field
		check(is_equal_approx(f.extension,.65 if jump else 1.55) and q.talents.wind_used!=jump,"jump/dive extension")
		finish(q)
		check(f.landed and q.ruling.caught and q.tape.highlight=="极限接杀","defense at actual position")
		review(q)
		evidence["jump" if jump else "dive"] = {"time":f.pressed_at,"reach":f.extension,"fielder":f.acrobat}
	var defense := situation(2)
	var field := defense.live.field
	field.primary = 11
	field.stretch("dive",1.,.35)
	field.update_attempt(1.49)
	check(field.failed and is_equal_approx(field.men[11].ready,2.34),"recovery penalty")
	var c := situation(3)
	var evt := M.Feed.E
	for i in 3:
		var events := [evt.at(.48,"contact",0,0,Vector3(0,1,0)),evt.at(1.42,"ground",0,0,Vector3(32,0,-12))]
		var out := c.ump.submit(c.ump.ticket("normal"),events)
		check(out.status=="committed" and out.call=="foul","F5 foul "+str(i))
		var trial := M.Situations.verdict(3,c.match_state,out)
		check(trial.is_empty() if i<2 else not trial.get("pass",true),"F5 limit "+str(i))
	var stop := situation(3)
	for i in 2:
		var r := stop.ump.submit(stop.ump.ticket(),[evt.at(.48,"plate",0,0,M.F.TARGET)])
		if i==1: check(M.Situations.verdict(3,stop.match_state,r).get("pass",false),"three-pitch challenge success")

func pitching() -> void:
	var q := M.new(M.STANCE,1.2)
	q.setup(1,1,{},631)
	check(not q.features and not q.can_steal() and q.talents.options(q.match_state,1).is_empty(),"default standard")
	for team in 2:
		var seen := {}
		for slot in [0,1,2,4,5,6,7]:
			q.practice_pitch(team,slot,0,0)
			var p := q.pitch
			seen[p.kind] = true
			check(p.contact_time>0 and p.contact_time<p.plate_time and p.plate_time<p.glove_time,"crossings")
			check(absf(p.launch.length()*3.6-q.pitcher_row.vmax*M.Pitch.RATIOS[p.kind])<.0001,"initial speed")
			if p.kind==5: check(signf(p.actual_break.x)==(1 if team==0 else -1) and p.actual_break.y>.15,"mirrored two-seam")
			q.start()
			finish(q)
			q.practice_pitch(team,slot,0,0,p)
			check(q.pitch.samples==p.samples,"exact repeat")
		check(seen.size()==7,"all seven")
	var peak := 0.
	var unique := {}
	for i in 128:
		var p := M.Pitch.new()
		p.execute(M.STANCE,6,M.F.TARGET,.84,.35,i)
		peak = maxf(peak,maxf(absf(p.actual_break.x),absf(p.actual_break.y)))
		unique[p.actual_break] = true
		var again := M.Pitch.new()
		again.execute(M.STANCE,6,M.F.TARGET,.84,.35,i)
		check(again.samples==p.samples,"repeatable flutter")
	check(peak<=.18 and unique.size()==128,"butterfly bound")
	evidence.flutter_max_m = peak
	var defense := situation(3)
	var s := defense.match_state
	s.bases = [1,5,4]
	s.strikes = 2
	check(defense.pitch_effects(1.).radius==.84 and defense.awaken(1,"last") and defense.pitch_effects(1.).radius==.75,"best modifier")
	check(not defense.awaken(1,"guard"),"one per side")
	var black := situation(4)
	var fx := black.pitch_effects(.94)
	check(fx.fresh and fx.speed==3. and fx.effort==1.25 and not black.pitch_effects(.90).has("speed"),"low stamina ace")
	var ai := black.brain
	ai.level = 2
	for i in 2: ai.remember(5,M.F.TARGET,false,false,0)
	check(is_equal_approx(ai.anticipate().weight,5.4) and ai.anticipate().latency==.1 and ai.ERROR_MS[2]==19,"D4 stronger repeat")
	check(black.talents.describe(black.match_state,ai.memory).contains("二缝线"),"reveals history")
	ai.remember(0,M.F.TARGET,false,false,0)
	check(not black.talents.describe(black.match_state,ai.memory).contains("二缝线"),"exact pitches only")

func derby() -> void:
	var q := M.new(M.STANCE,1.2)
	q.start_derby({"easy":false,"features":true},6524)
	check(not q.features and not q.allow_focus and not q.horizontal,"standard locked")
	for i in 10:
		if i: q.next_machine_ball()
		q.start()
		if i%2==0: hit(q,M.Swing.POWER,-.004,.0265)
		else: finish(q)
	check(q.distances.size()==10 and q.bombs==5 and q.best>120. and q.total>600.,"derby fair distances")
	evidence.derby = q.score_row()
	var machine := M.new(M.STANCE,1.2)
	machine.start_derby({"easy":true},2)
	for i in 1000:
		if machine.invalid_delivery: break
		machine.next_machine_ball()
	check(machine.invalid_delivery and not M.Ball.Zone.contains(machine.pitch.actual),"machine error")
	machine.start()
	finish(machine)
	check(machine.distances.is_empty() and machine.group.is_empty(),"excluded")
	var pole := M.Flight.new()
	pole.launch(Vector3(0,1,0),44.,22.,1300.,45.04)
	check(pole.pole and pole.over_wall,"pole contact")
	var obs := M.Feed.observations(q.pitch,_fake_contact(),pole)
	check(obs.back().type=="pole","marked as pole")

func _fake_contact() -> M.Swing:
	var swing := M.Swing.new()
	swing.hit = true
	swing.elevation = 22.
	return swing

func results() -> void:
	var path := DIR+"results-%d.json"%Time.get_ticks_usec()
	var rec := Records.new(path)
	var best := {"homers":2,"best":132000,"total":234560}
	var other := {"homers":2,"best":132000,"total":234559}
	check(rec.record_derby(other,0) and rec.record_derby(best,0) and rec.record_derby(best,0),"persist ties")
	check(rec.rank(best,0)==1 and rec.rank(other,0)==3 and rec.rank(other,1)==1,"two boards and tied places")
	check(rec.rank({"homers":3,"best":100000,"total":200000},0)==1 and rec.rank({"homers":2,"best":131999,"total":999999},0)==4,"H then distance then sum")
	for n in [4,2,6]:
		check(rec.record_challenge({"index":4,"pass":true,"pitches":n},["walk","home_run"]),"write")
	var read := Records.new(path)
	check(read.cleared(4) and read.progress["4"].fewest==2 and read.progress["4"].branches.size()==2,"progress restored")
	var out := FileAccess.open(path,FileAccess.WRITE)
	out.store_string("bad data")
	out.close()
	var backup := Records.new(path)
	check(backup.cleared(4) and backup.warning!="","recover backup")
	var old := Profile.DEFAULTS.duplicate(true)
	for key in ["features","light","strong","replays"]: old.erase(key)
	old.master = 53
	old.keys.book = KEY_H
	old.buttons.power = JOY_BUTTON_LEFT_STICK
	old.last = 2
	var json := JSON.stringify(old)
	out = FileAccess.open(path,FileAccess.WRITE)
	out.store_string(JSON.stringify({"mode":"settings","version":1,"payload":json,"check":json.sha256_text()}))
	out.close()
	var migrated := Profile.new(path)
	var settings := migrated.load_values()
	check(migrated.code("book",false)==KEY_H and migrated.code("traits",false)!=KEY_H and settings.last==4,"preserve prior shortcuts")
	check(migrated.code("power",true)==JOY_BUTTON_LEFT_STICK,"legacy pad")
	check(settings.master==53 and not settings.features and settings.replays,"P4 controls and settings migration")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	branches()
	running()
	fielding()
	pitching()
	derby()
	results()
	var report := JSON.stringify({"checks":checks,"errors":errors,"observations":evidence,"engine":Engine.get_version_info().string})
	var f := FileAccess.open(DIR+"simulation.json",FileAccess.WRITE)
	f.store_line(report)
	f.close()
	print("P5_TEST ",report)
	quit(0 if errors.is_empty() else 1)
