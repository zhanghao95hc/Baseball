extends SceneTree
const State = preload("res://rules/match_state.gd")
const U = preload("res://rules/umpire.gd")
const Book = preload("res://rules/scorebook.gd")
const E = preload("res://rules/events.gd")
const X = preload("res://rules/examples.gd")
const F = preload("res://field/dimensions.gd")
var errors := []
var checks := 0
var group := ""
var results := []
var report := {}

func _initialize() -> void:
	for no in range(1,16):
		for variant in X.VARIANTS.get(no,[""]).size():
			_case(no,variant)
	_extra()
	check(results.size()==22 and report.get("sections",0)==5,"suite completed")
	report.engine = Engine.get_version_info().string
	report.checks = checks
	report.failures = errors
	report.cases = results
	if "--record" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.p2-captures"))
		var log_file := FileAccess.open("res://.p2-captures/verification.json",FileAccess.WRITE)
		log_file.store_line(JSON.stringify(report,"  "))
	print("P2 %d cases / %d checks / %d failures"%[results.size(),checks,errors.size()])
	quit(int(not errors.is_empty()))

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(group+" "+label)
		push_error(errors[-1])

func send(u: U, events: Array, action := "normal", info := {}) -> Dictionary:
	return u.submit(u.ticket(action,info),events)

func invariants(u: U, a: Dictionary, r: Dictionary) -> void:
	var s := u.state
	check(r.status=="committed","must commit")
	if r.status!="committed":
		return
	check(s.validation_error()=="","valid unique runners, line score and counts")
	check(s.version==a.version+1 and s.plate==a.plate+int(r.completed),"one pitch and PA")
	check(s.cursor[a.side]==(a.cursor[a.side]+int(r.completed))%9 and s.cursor[1-a.side]==a.cursor[1-a.side],"batting order")
	var n: int = a.outs+r.outs.size()
	check(n<=3 and s.outs==(0 if n==3 and not s.finished else n),"out count")
	check(s.score[a.side]==a.score[a.side]+r.scorers.size() and s.score[1-a.side]==a.score[1-a.side],"score")
	check(s.pitch_count[1-a.side]==a.pitch_count[1-a.side]+1,"pitch charged")
	for i in 2:
		var row: Dictionary = u.book.teams[i]
		check(row.R==s.score[i] and row.P==s.pitch_count[i],"team and inning totals")
		check(row.PA==row.AB+row.BB+row.SH+row.SF and row.H<=row.AB,"PA/AB")

func _case(no: int, variant: int) -> void:
	group = "R%02d.%d"%[no,variant]
	var s := X.field_state(no,variant)
	var u := U.new(s)
	var r := {}
	var previous := errors.size()
	var row := {"id":group,"before":s.snapshot(),"pitches":[]}
	for entry in X.inputs(no,variant):
		var a := s.snapshot()
		var p := u.ticket(entry.action,{"kind":0,"speed":140/3.6,"cost":2.0,"streams":{"pitch":73}})
		r = u.submit(p,entry.events)
		invariants(u,a,r)
		if r.status!="committed":
			print(group," ",r)
			return
		var frozen := s.snapshot()
		var repeat := u.submit(p,entry.events)
		check(repeat.get("duplicate_submission",false) and frozen==s.snapshot(),"single settlement")
		row.pitches.append({"call":r.call,"reason":r.reason,"outs":r.outs,"scorers":r.scorers,
			"strikes":s.strikes,"balls":s.balls,"notes":r.notes})
		if no==2 and entry.action!="bunt":
			check(s.strikes==2 and s.batter()==4 and r.call=="foul","protect two strikes")
	var team: Dictionary = u.book.teams[row.before.side]
	match no:
		1: check([s.strikes,s.balls]==[1-variant,variant],"edge tolerance")
		2: check(team.K==1 and s.outs==1 and s.batter()==5 and s.pitch_count[1]==3 and s.strikes==0,"bunt K")
		3: check(s.bases==[4,2,1] and s.score==[0,0] and team.BB==1 and team.AB==0,"walk gap")
		4: check(s.bases==[4,3,2] and s.score==[1,0] and team.BB==1 and team.RBI==1,"forced run")
		5: check(s.outs==2 and r.outs[1].kind=="tag" and r.outs[1].time==2.84 and r.notes.any(func(n):return n.kind=="no_force"),"force removed")
		6: check(s.score==[0,0] and s.side==1 and r.double_play and r.pending.size()==1 and r.outs[1].kind=="before_first" and team.RBI==0,"double play cancels")
		7: check(s.side==1 and s.score[0]==int(variant==0) and r.outs[0].kind=="tag","time play")
		8: check(s.score==[1,0] and s.outs==2 and team.SF==1 and team.AB==0 and team.RBI==1,"sacrifice fly")
		9: check((s.strikes==1 and not r.completed and not r.fair) if variant==0 else (r.fair and s.bases[0]==4 and team.H==1),"before bag")
		10: check(s.outs==1 and s.bases==[3,2,0] and r.popup and r.caught==bool(variant),"infield fly")
		11: check(s.finished and s.winner==1 and s.lines[-1]==[0,-1],"skip bottom")
		12:
			check(s.finished and s.winner==1 and r.walkoff and s.score==[2,3+variant*3],"walkoff")
			check(team.HR==variant and team.BB==1-variant and team.RBI==1+3*variant,"walkoff stats")
			if variant==1:
				check(r.scorers==[11,12,13,14],"HR order")
		13:
			if variant==0:
				check(s.finished and s.inning==3 and s.winner==-1,"draw")
			else:
				check(not s.finished and s.inning==4 and s.side==0 and s.outs==0 and s.bases==[0,3,0] and s.batter()==4 and s.pitch_count==[1,0],"extra runner")
		14:
			check(s.side==1 and s.cursor[0]==0 and s.bases==[0,0,0] and s.balls+s.strikes==0,"wrap")
			for i in 3:
				send(u,[X.hit(),X.glove(2,2),X.settled(2.6)])
			check(s.side==0 and s.batter()==1 and s.inning==2 and s.bases==[0,0,0],"next attack")
		15: check(s.bases==[0,4,3] and team.HR==0 and team.H==1 and r.call=="ground_double","ground double")
	row.after = s.snapshot()
	row.passed = errors.size()==previous
	results.append(row)
	print(group," ",r.call," ",s.score," ",row.passed)

func _extra() -> void:
	report.sections = 0
	_transactions()
	_boundary()
	_forces()
	_scoring()
	_matches()

func _transactions() -> void:
	group = "C1"
	var s := State.new("release")
	var u := U.new(s)
	var snapshot := s.snapshot()
	var p := u.ticket("normal",{"cost":2.0,"focus":true,"streams":{"scatter":9931},"commands":[{"aim":"hidden"}]})
	check(u.submit(p,[E.at(.1,"invented")]).status=="invalid" and s.snapshot()==snapshot,"reject unknown")
	check(u.submit(p,[E.at(.1,"tag",9,1)]).status=="invalid" and s.snapshot()==snapshot,"wrong defender")
	check(u.submit(p,[]).status=="live" and s.pitch_count==[0,1] and s.focus==[1,2],"release costs once")
	check(u.submit(u.ticket("power"),[]).status=="invalid","reject altered release")
	check(u.submit(p,[X.hit(),X.ground(),X.glove(1,14)]).status=="live","control alone")
	check(u.submit(p,[X.settled(5.99)]).status=="live","disputed player")
	var retry := u.submit(p,[X.settled(6.0)])
	check(retry.status=="retry" and u.diagnostics.size()==1 and s.snapshot()==snapshot and retry.retry.streams==p.streams,"restore ticket and resources")
	p = retry.retry
	var a := u.submit(p,X.foul())
	check(a.status=="committed" and s.strikes==1 and s.pitch_count[1]==1 and s.focus[0]==1 and is_equal_approx(s.stamina[1],108.8),"foul retains budget")
	var public_row: Dictionary = u.book.history(1,19)[0]
	check(not public_row.has("commands") and not public_row.has("streams"),"no private plan in history")
	public_row.before.cursor[0] = 7
	check(u.book.history()[0].before.cursor[0]==0,"isolated read")
	var replay := u.record(p.id)
	check(replay.events[0].seq==1 and replay.events[0].tick==51 and is_equal_approx(replay.events[0].fraction,.6),"subtick evidence")
	check(U.new(State.new("release")).submit(replay.ticket,replay.events).after==a.after,"reproduce")
	var late := U.new(State.new("swing-after-release"))
	var release := late.ticket()
	check(late.submit(release,[]).status=="live" and late.state.pitch_count==[0,1],"release before swing")
	var boost := E.at(.12,"focus",1)
	var power := E.at(.23,"swing",1,0,Vector3.ZERO,{"action":"power"})
	check(late.submit(release,[boost]).status=="live" and late.state.focus==[1,2],"post-release focus")
	check(late.submit(release,[boost]).status=="invalid" and late.state.focus==[1,2],"reject second focus")
	check(late.submit(release,[power,power]).status=="invalid" and late.state.strikes==0,"reject second swing")
	var out := late.submit(release,[power,X.plate(.65)])
	check(out.call=="swing_miss" and late.book.history()[0].action=="power" and late.state.focus==[1,2],"late swing recorded")
	var malformed := State.new("bad")
	malformed.order[0][0] = 2
	check(send(U.new(malformed),[X.plate(0)],"take").status=="invalid","duplicate player")
	malformed = State.new()
	malformed.players[1].position = "P"
	check(malformed.validation_error()=="invalid_defense","missing shortstop")
	var live := U.new(State.new("calm"))
	var ticket := live.ticket("normal")
	check(live.submit(ticket,[X.hit(),X.settled(6)]).status=="live","long flight")
	check(live.submit(ticket,[X.glove(6.2,11),X.settled(6.799)]).status=="live","599 ms")
	check(live.submit(ticket,[E.at(6.8,"check",0,0,Vector3.ZERO,{"pending":true})]).status=="live","pending throw")
	check(live.submit(ticket,[X.settled(6.81)]).status=="committed","settle")
	check(live.submit(ticket,[X.settled(8)]).duplicate_submission and live.state.version==1,"repeat idempotent")

	report.sections += 1

func _boundary() -> void:
	group = "C2/C3"
	var u := U.new(State.new())
	check(send(u,[X.plate(0,.8,true)],"take").call=="ball","bounce")
	check(send(u,[X.plate(.43)],"bunt").call=="swing_miss","miss outside")
	check(send(u,[X.plate(.42)],"power").call=="swing_miss","power miss")
	check(send(u,[X.hit(),X.glove(2,11,Vector3(-15,1,-10)),X.settled(2.7)],"bunt").call=="catch","caught foul before K")
	u = U.new(X.field_state(9))
	var p := u.ticket("normal")
	check(u.submit(p,[X.hit(),X.ground()]).call=="","ground undecided")
	check(u.submit(p,[E.at(.98,"pass",0,0,F.FIRST)]).fair,"line fair")
	var a := u.submit(p,[X.glove(2,14,Vector3(25,.3,-19)),E.at(4,"arrive",4,1),X.settled(5)])
	check(a.hit and a.fair,"stays fair")
	u = U.new(X.field_state(9))
	a = send(u,[X.hit(),X.ground(),E.at(.7,"deflect",14,0,Vector3(8,.5,-6))])
	check(a.call=="foul","ball not feet")
	u = U.new(X.field_state(9))
	a = send(u,[X.hit(),E.at(3.1,"pole",0,0,F.edge(PI/4)+Vector3.UP*3.21)])
	check(a.call=="home_run" and a.scorers==[4],"pole")
	u = U.new(X.field_state(9))
	a = send(u,[X.hit(),E.at(3.1,"wall",0,0,Vector3(0,2,-120)),X.glove(4,11),E.at(4.1,"arrive",4,1),X.settled(5)])
	check(a.hit and not a.caught and a.call=="fair","wall rebound")
	for item in [[30,.35,"normal",false,true],[29,.4,"normal",false,false],[30,.34,"normal",false,false],[40,.5,"bunt",false,false],[40,.5,"normal",true,false]]:
		u = U.new(X.field_state(10))
		var contact := X.hit(item[0],item[1])
		contact.data.line_drive = item[3]
		p = u.ticket(item[2])
		a = u.submit(p,[contact])
		check(a.popup_possible==item[4],"popup limits")
		a = u.submit(p,[X.foul()[1]])
		check(not a.popup and a.call=="foul" and a.outs.is_empty(),"popup canceled")
	u = U.new(X.field_state(10))
	a = send(u,[X.hit(50,.45),E.at(1.9,"deflect",17,0,Vector3(0,1,-21)),X.glove(2.1,17),X.settled(2.7)])
	check(a.popup and a.caught and a.outs.size()==1,"popup caught once")

	report.sections += 1

func _forces() -> void:
	group = "C4"
	var u := U.new(X.field_state(5))
	var p := u.ticket("normal")
	var a := u.submit(p,[X.hit(),E.at(.7,"leave",3),X.glove(2.0,11),E.at(2.4,"throw",11,1),X.glove(3,14)])
	check(a.status=="live" and a.outs.size()==1,"early leave must return")
	a = u.submit(p,[E.at(3.05,"step",14,1),X.settled(3.7)])
	check(a.outs.size()==2 and a.outs[1].kind=="retouch","retouch not a force")
	u = U.new(X.field_state(5))
	a = send(u,[X.hit(),E.at(.7,"leave",3),X.glove(2.0,11),E.at(2.4,"throw",11,1),X.glove(3,14),
		E.at(3.05,"step",14,1),E.at(3.05,"arrive",3,1),X.settled(3.7)])
	check(a.outs.size()==1 and a.bases==[3,0,0],"tie retouch safe")
	for seconds in [3.000012,3.000010,3.000009]:
		u = U.new(X.field_state(9))
		a = send(u,[X.hit(),X.ground(),X.glove(1,14),E.at(3.000010,"step",14,1),
			E.at(seconds,"arrive",4,1),X.settled(4)])
		check(a.hit==(seconds<=3.000010) and a.outs.size()==int(seconds>3.000010),"substep race")
	u = U.new(X.field_state(9))
	a = send(u,[X.hit(),X.ground(),E.at(1,"step",14,1),X.glove(2,14),E.at(3,"tag",13,4),
		E.at(3.1,"arrive",4,1),E.at(3.2,"tag",14,4),X.settled(4)])
	check(a.hit and a.outs.is_empty(),"wrong fielder and first-base safe area")
	u = U.new(X.field_state(10))
	a = send(u,[X.hit(),X.ground(),X.glove(1,14),E.at(1.1,"step",14,1),
		E.at(1.3,"arrive",3,2),E.at(1.6,"arrive",3,1),E.at(1.8,"arrive",2,2),X.settled(2.5)])
	check(a.bases==[3,2,0] and a.notes.any(func(n): return n.kind=="yield"),"lead runner priority")
	u = U.new(X.field_state(5))
	a = send(u,[X.hit(),E.at(.52,"leave",3),X.foul()[1]])
	check(a.bases==[3,0,0] and a.outs.is_empty(),"dead foul restores runners")
	u = U.new(X.field_state(5))
	u.state.outs = 2
	a = send(u,[E.at(.15,"leave",3),X.plate(0),X.glove(.6,13),E.at(.65,"throw",13,2),
		X.glove(2,12),E.at(2.1,"tag",12,3)],"take",{"steal":true})
	check(a.status=="committed" and not a.completed and u.state.side==1 and u.state.cursor[0]==3 and u.state.strikes==0,"unfinished PA carried over")

	report.sections += 1

func _scoring() -> void:
	group = "C5/C6"
	var u := U.new(X.field_state(12))
	var a := send(u,[X.hit(),X.ground(),X.glove(2,1),E.at(2.5,"arrive",11,4),
		E.at(2.6,"arrive",12,3),E.at(2.8,"arrive",12,4),E.at(3.1,"arrive",13,2),
		E.at(3.5,"arrive",14,1),X.settled(4.1)])
	check(a.walkoff and a.scorers==[11] and u.state.score==[2,3] and u.book.teams[1].RBI==1,"ordinary walkoff capped")
	check(u.book.turning_point().id==a.id and u.book.turning_point().batter_name=="夏野","turning point")
	check(send(u,[X.plate(0)],"take").reason=="game_over","final locked")
	u = U.new(X.field_state(12))
	a = send(u,[X.hit(),X.ground(),X.glove(2,4),E.at(2.5,"arrive",11,4),E.at(2.6,"step",4,1)])
	check(not a.walkoff and a.scorers.is_empty() and u.state.winner==-1 and u.state.finished,"walkoff overturned")
	u = U.new(X.field_state(5))
	a = send(u,[X.hit(),X.ground(),X.glove(1,14),E.at(1.1,"step",14,1),E.at(3.2,"arrive",3,2),X.settled(4)],"bunt")
	check(a.sac_bunt and u.book.teams[0].SH==1 and Book.average(u.book.teams[0])=="—","sac bunt no AB")
	for eta in [3.95,4.0,4.10]:
		u = U.new(X.field_state(5))
		a = send(u,[X.hit(),X.ground(),X.glove(1,17),E.at(1.2,"throw",17,2,Vector3.ZERO,{"first_eta":eta}),
			X.glove(2.3,12),E.at(2.4,"step",12,2),E.at(4.0,"arrive",4,1),X.settled(4.6)])
		check(a.choice==(eta<4.0) and a.hit==(eta>=4.0),"fielder choice estimate")
	u = U.new(X.field_state(6))
	var packet := u.ticket("normal")
	var events: Array = X.inputs(6)[0].events
	a = u.submit(packet,events.slice(0,8))
	check(a.pending.size()==1 and u.state.score==[0,0] and u.book.history().is_empty(),"pending invisible")
	a = u.submit(packet,events.slice(8))
	check(a.status=="committed" and a.scorers.is_empty() and u.book.teams[0].RBI==0,"no transient run")
	u = U.new(State.new())
	send(u,[X.hit(),X.ball_out()])
	send(u,[X.hit(),X.ball_out()])
	check(u.book.people[1].R==1 and u.book.people[2].HR==1 and u.book.teams[0].H==2 and Book.average(u.book.teams[0])=="1.000","player/team totals")

	report.sections += 1

func _matches() -> void:
	group = "continuous"
	for length in [3,9]:
		var u := U.new(State.new("extra",length,true))
		var s := u.state
		for i in length*6:
			var a := send(u,[X.hit(),X.glove(2,s.fielder("CF")),X.settled(2.6)])
			check(a.status=="committed" and s.validation_error()=="","advance half")
		check(s.inning==length+1 and s.bases==[0,9,0] and s.batter()==1 and s.plate==length*6+1,"extra previous slot wraps")
		for i in 3:
			send(u,[X.hit(),X.glove(2,11),X.settled(2.6)])
		check(s.side==1 and s.bases==[0,19,0] and s.pitch_count[0]==length*3,"equal opportunity")
		var win := send(u,[X.hit(),X.ball_out()])
		check(win.walkoff and s.finished and s.winner==1 and s.score==[0,2],"extra HR ends")
	report.sections += 1
