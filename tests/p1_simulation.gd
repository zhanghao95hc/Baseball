extends SceneTree
const F = preload("res://field/dimensions.gd")
const Pitch = preload("res://simulation/pitch.gd")
const Swing = preload("res://simulation/swing.gd")
const Focus = preload("res://simulation/focus.gd")
const Flight = preload("res://simulation/batted_ball.gd")
const Zone = preload("res://rules/zone.gd")
var failed: Array[String] = []
var checks := 0
var data := {}

func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failed.append(name)
		push_error(name)

func shot(mode: int, ms: float, dx := 0.0, dy := 0.0, left := false) -> Swing:
	var s := Swing.new()
	s.evaluate(mode,.5-Swing.LEAD[mode]+ms/1000.0,F.TARGET,.5,F.TARGET+Vector3(dx,dy,0)*.01,35,left)
	return s

func _initialize() -> void:
	var p := Vector3(0,.80,F.CONTACT)
	var regular := Flight.new()
	var strong := Flight.new()
	var live := Flight.new()
	regular.launch(p,34,12,900,0,false)
	strong.launch(p,45.53,27,1448,0,false)
	live.launch(p,45.53,27,1448)
	var normal := -regular.landing.z
	var power := -strong.landing.z
	data.H5 = {"normal_m":normal,"power_m":power,"height_at_120m":strong.wall_height,"cleared":live.over_wall}
	check(absf(normal-49)<=1,"H5 ordinary")
	check(absf(power-126)<=1 and absf(strong.wall_height-4.8)<=.30,"H5 power")
	check(live.over_wall,"H5 home run trajectory")
	var rebound := Flight.new()
	rebound.launch(p,45.0,24,1300)
	check(rebound.wall_time>0 and not rebound.over_wall and -rebound.samples[-1].z < 120,"D1 rebound")
	for mode in [Swing.NORMAL,Swing.POWER]:
		var dt: float = Swing.WINDOW[mode]
		var a: float = Swing.RADII[mode].x
		var b: float = Swing.RADII[mode].y
		check(shot(mode,dt,a).hit and shot(mode,-dt,0,-b).hit,"B2 inclusive")
		check(not shot(mode,dt+.01).hit and not shot(mode,0,a+.01).hit and not shot(mode,0,0,b+.01).hit,"B2 outside")
	var mid := shot(Swing.NORMAL,0)
	var late := shot(Swing.NORMAL,38)
	data.T02 = []
	for s in [mid,late,shot(Swing.NORMAL,38,0,0,true)]:
		data.T02.append([s.quality,s.exit_speed,s.spray,s.elevation,s.rpm])
	check(mid.hit and mid.barrel() and is_equal_approx(mid.quality,1.0) and mid.exit_speed==34 and mid.spray==0 and mid.elevation==12 and mid.rpm==900,"T02 ideal")
	check(late.hit and is_equal_approx(late.quality,.8875) and is_equal_approx(late.spray,29.0) and is_equal_approx(late.exit_speed,31.525),"T02 late")
	for t in [-38,0,38]:
		var r := shot(Swing.NORMAL,t)
		var l := shot(Swing.NORMAL,t,0,0,true)
		check(is_equal_approx(r.spray,-l.spray) and r.exit_speed == l.exit_speed,"T02 mirror")
	check(shot(Swing.BUNT,0).exit_speed==4 and not shot(Swing.BUNT,.1).hit,"B2 bunt")
	check(is_equal_approx(shot(Swing.POWER,0).exit_speed,42.0),"B3 power")
	var corner := F.zone()[0]
	check(Zone.contains(corner+Vector3.LEFT*F.RADIUS) and not Zone.contains(corner+Vector3(-.03,.03,0)),"C2 corner")
	check(not Zone.contains(F.TARGET,true),"C2 bounced")
	_test_pitch()
	_test_focus()
	data.checks = checks
	data.failures = failed
	print(JSON.stringify(data))
	if "--record" in OS.get_cmdline_user_args():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.p1-captures"))
		var f := FileAccess.open("res://.p1-captures/simulation.json",FileAccess.WRITE)
		f.store_line(JSON.stringify(data,"  "))
	quit(0 if failed.is_empty() else 1)

func _test_pitch() -> void:
	var start := Vector3(-.50,2.05,-16.74)
	var pitcher := Pitch.new()
	data.B5 = []
	for i in 3:
		pitcher.fixed(start,i)
		var moved := pitcher.actual_break
		data.B5.append([pitcher.launch.length()*3.6,moved.x*100,moved.y*100])
		check(moved.distance_to(Pitch.MOVEMENT[i])<.03 and pitcher.planned.distance_to(pitcher.actual)<.001,"B5 fit")
		for target in F.zone():
			pitcher.execute(start,i,target,.6,.35,1234)
			var path := pitcher.samples
			check(pitcher.offset.length()<=pitcher.dispersion and (target+pitcher.offset).distance_to(pitcher.actual)<.001,"B4 scatter")
			pitcher.execute(start,i,target,.6,.35,1234)
			check(path==pitcher.samples,"B4 same seed")
	check(is_equal_approx(100-35*Pitch.cost(0,.5),30.0),"B4 stamina")
	check(is_equal_approx(Pitch.speed_for(0,1,0)*3.6,131.6),"B4 exhausted")
	check(is_equal_approx(Pitch.radius(.5,.10,.20),.155),"B4 radius")

func _test_focus() -> void:
	var focus := Focus.new()
	focus.unlimited = false
	for i in 2:
		focus.next_pitch()
		check(focus.start() and not focus.start(),"T04 once")
		check(is_equal_approx(focus.advance(.50,1),.35*.65+.15) and focus.active==0,"T04 real duration")
		check(not focus.start(),"T04 release and repress")
	focus.next_pitch()
	check(not focus.start() and focus.remaining==0 and focus.advance(.2,1)==.2,"T04 limit")
	focus.unlimited = true
	check(focus.start(),"F6 unlimited")
	focus.stop()
	check(not focus.start() and focus.advance(.4,.8)==.4*.8,"T04 release")
