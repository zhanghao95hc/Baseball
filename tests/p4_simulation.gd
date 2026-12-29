## P4 isolated settings, lineup, assistance, replay and long-fly regressions.
extends SceneTree
const Match = preload("res://simulation/quick_game.gd")
const Profile = preload("res://simulation/preferences.gd")
const Swing = Match.Swing
const DIR := "res://.p4-captures/"
const DT := 1.0 / 120
var failures := []
var checks := 0

func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failures.append(name)
		push_error(name)

func write(path: String, text: String) -> void:
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(text)
	file.close()

func settings() -> void:
	var file := DIR+"profile-%d.json"%Time.get_ticks_usec()
	var p := Profile.new(file)
	p.values.first = false
	p.values.size = 2
	p.values.master = 40
	check(not p.bind("base1",KEY_W,false) and not p.bind("base1",KEY_ESCAPE,false),"conflicting controls")
	check(p.bind("book",KEY_H,false) and p.bind("power",JOY_BUTTON_LEFT_STICK,true),"rebind")
	check(p.save() and p.serial==1,"save")
	write(file+".new","{")
	var next := Profile.new(file)
	var loaded := next.load_values()
	check(not loaded.first and loaded.size==2 and loaded.master==40,"interrupted write")
	check(next.code("book",false)==KEY_H and next.code("power",true)==JOY_BUTTON_LEFT_STICK,"restored bindings")
	next.values.master = 60
	check(next.save() and next.serial==2 and FileAccess.file_exists(file+".bak"),"rotate")
	write(file,FileAccess.get_file_as_string(file).replace('"check":"','"check":"broken'))
	var recovered := Profile.new(file)
	check(recovered.load_values().master==40 and recovered.warning!="" and recovered.serial==1,"restore backup")
	check(recovered.save() and recovered.serial==2,"recovered write")
	var future := JSON.stringify({"version":Profile.VERSION+1})
	write(file,future)
	var protected := Profile.new(file)
	protected.load_values()
	check(protected.read_only and not protected.save() and FileAccess.get_file_as_string(file)==future,"preserve newer profile")
	for name in [file,file+".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(name))

func setup() -> void:
	for team in 2:
		for side in 2:
			var d := Match.new(Match.STANCE,1.2)
			d.setup(team,side,{"easy":true,"auto":true,"horizontal":true},12194)
			var state := d.match_state
			check(state.validation_error()=="" and state.teams[side]==Match.TEAM[team],"school and order")
			check(state.order[side][0]==team*10+1 and state.innings==3 and d.batting==(side==0),"first batter")
			check(d.brain.anticipate().latency==.18 and not d.live.throws.manual,"easy level")
			check(is_equal_approx(state.stamina[side],110.8 if team else 90.4),"pitcher stamina")
			check(d.repertoire==(Match.SLOTS if d.pitcher_row.left else Match.LIN),"repertoire")
	var a := Swing.new()
	var b := Swing.new()
	for cmd in [a,b]:
		cmd.evaluate(Swing.NORMAL,.5-.145+.084,Vector3(.18,0,0),.5,Vector3.ZERO,35,false,50,50,50,cmd==b)
	check(not a.hit and b.hit and not a.in_time and not a.on_target,"normal bat easy window")
	check(Swing.radii(Swing.POWER,50,true)==Swing.radii(Swing.POWER,50,false),"unchanged power")
	var bat := Match.new(Match.STANCE,1.2)
	bat.setup(1,0,{"horizontal":true},12)
	bat.start()
	bat._offer(Swing.NORMAL,bat.pitch.contact_time-.145,bat.pitch.contact+Vector3(.1,.05,0))
	check(bat.swing.diff.is_equal_approx(Vector2(-7.5,-5)),"horizontal only")

func drills() -> void:
	var a := Match.new(Match.STANCE,1.2)
	var b := Match.new(Match.STANCE,1.2)
	for d in [a,b]:
		d.setup(1,0,{},909)
		d.start()
	check(a.pitch.samples==b.pitch.samples,"independent repeatable pitch")
	var copy := a.pitch
	var snapshot := a.match_state.snapshot()
	var d := Match.new(Match.STANCE,1.2)
	d.setup(1,0,{},819)
	for team in 2:
		for i in 3:
			d.practice_pitch(team,i,1+i,i)
			check(d.pitch.kind==(Match.LIN if team else Match.SLOTS)[i] and d.pace==i,"pitcher and speed")
			check(Vector2(d.pitch.planned.x,d.pitch.planned.y)==Match.ZONE[1+i],"requested location")
	d.practice_pitch(0,0,0,0,copy,-1,snapshot.batter)
	d.start()
	for i in 500:
		d.advance(DT)
		if d.state==Match.REVIEW:
			break
	check(d.group.size()==1 and d.stats().contact=="—" and d.stats().median=="—","training report empty denominators")
	check(a.match_state.snapshot()==snapshot and copy.samples==b.pitch.samples and a.ump.book.history().is_empty(),"no write through")
	check(d.pitch==copy and d.row==a.row and d.pitcher_row==a.pitcher_row,"reuse original players and pitch")

func long_fly() -> void:
	# A fast trailing runner reaches the bag before a two-out fly lands.
	var d := Match.new(Match.STANCE,1.2)
	d.setup(1,0,{},240137,true)
	var s := d.match_state
	s.outs = 2
	s.cursor[0] = 4
	s.bases = [14,0,13]
	d.ready_pitch()
	var packet := d.ump.ticket("normal",{})
	var e = Match.Live.E
	var events := [e.at(0,"contact"),e.at(.01,"leave",14),e.at(.01,"leave",13),
		e.at(3.86,"arrive",15,1),e.at(3.91,"arrive",13,4),e.at(3.95,"arrive",14,2),
		e.at(4.2,"ground",0,0,Vector3(0,0,-74)),e.at(4.9,"control",1,0,Vector3(0,0,-75)),e.at(5.6,"check")]
	var r := d.ump.submit(packet,events)
	check(r.status=="committed" and s.score==[1,0] and s.bases==[15,14,0],"two out advance before ground")
	check(s.validation_error()=="","legal occupied bases")

func endings() -> void:
	for sample in ["skip","tie","visitor","walkoff","switch"]:
		var d := Match.new(Match.STANCE,1.2)
		var side := 0 if sample in ["skip","switch"] else 1
		d.setup(side,side,{},723)
		var s := d.match_state
		s.inning = 3
		s.side = side
		s.score = [int(sample=="visitor"),int(sample=="skip")]
		s.lines = [s.score.duplicate(),[0,0],[0,null if not side else 0]]
		s.outs = 2
		s.strikes = 2
		if sample=="walkoff":
			s.balls = 3
			s.bases = [19,18,17]
		d.ump = Match.Referee.new(s)
		d.ready_pitch()
		d.pitch.planned = Vector3(0,.32 if sample=="walkoff" else .80,Match.F.FRONT)
		d.pitch._fit(d.origin,1.0,d.pitcher_row.spin,d.pitcher_row.left,d.pitcher_row.vmax)
		d._begin()
		for tick in 420:
			d.advance(DT)
			if d.state==Match.REVIEW:
				break
		check(d.state==Match.REVIEW and d.recorded.size()==1 and s.validation_error()=="","end state "+sample)
		if sample=="switch":
			check(d.change_ends() and not s.finished and s.outs==0 and s.side==1 and s.inning==3,"bottom still needed")
			var stamina := s.stamina.duplicate()
			d.ready_pitch()
			check(not d.batting and s.stamina==stamina and d.aim==Match.F.TARGET,"switch camera and keep fatigue")
			continue
		var page := d.report()
		check(s.finished and not d.change_ends() and page.summary[side].PA==1 and page.summary[1-side].P==1,"box "+sample)
		check(page.turn.pitch==1 and page.sample.pitch==d.pitch and page.sample.before.outs==2,"turn "+sample)
		match sample:
			"skip": check(page.lines[2][1]==-1 and page.winner==1,"no bottom when home ahead")
			"tie": check(page.winner==-1 and page.scores==[0,0],"no extra inning")
			"visitor": check(page.winner==0 and page.scores==[1,0],"away wins")
			"walkoff": check(page.turn.walkoff and page.summary[1].BB==1 and page.scores==[0,1],"walkoff walk")
		var repeat := d.ump.submit(page.sample.ticket,[])
		check(repeat.duplicate_submission and d.report().summary==page.summary and s.version==1,"no double entry "+sample)

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	settings()
	setup()
	drills()
	long_fly()
	endings()
	var result := {"checks":checks,"failures":failures,"engine":Engine.get_version_info().string}
	write(DIR+"simulation.json",JSON.stringify(result,"  ")+"\n")
	print("P4_TEST ",JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
