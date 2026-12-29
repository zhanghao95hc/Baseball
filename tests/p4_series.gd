## H5. Drive both ends with the public-information AI. Only windup and
## post-call waits are omitted. Interception, throws and runners use 120 Hz.
extends SceneTree
const Match = preload("res://simulation/quick_game.gd")
const DT := 1.0/120
var errors := []
var data := []
var elapsed := 0

func game(id: int, mirror: bool) -> void:
	var d := Match.new(Match.STANCE,1.2)
	var seed_value := 240031+id*53
	d.setup(1,id%2,{"auto":true},seed_value,mirror)
	var s := d.match_state
	var foul := 0
	var chase := 0
	var outsides := 0
	var balls_live := 0
	var longest := 0.0
	while not s.finished and s.version<260:
		if s.version:
			d.ready_pitch()
		# AI pitching to AI. Same visible prefix, observation noise and reaction
		# delay as the human pitching route. No human control provider attached.
		d.batting = true
		d.start()
		d.batting = false
		d.prior = d.brain.anticipate()
		d.t = .2
		var version := s.version
		for i in 3600:
			d.advance(DT)
			if d.settled>=0:
				break
		if d.settled<0 or d.ruling.get("status")!="committed" or s.validation_error()!="" or s.version!=version+1:
			errors.append([seed_value,mirror,version,d.ruling.get("status"),s.validation_error()])
			print("P4_FAILURE ",errors.back())
			return
		if d.ump.submit(d.recorded.back().ticket,[]).get("duplicate_submission")!=true or s.version!=version+1:
			errors.append([seed_value,mirror,version,"duplicate"])
			return
		foul += int(d.ruling.call=="foul")
		if Match.Ball.pitch_call(d.pitch.actual,false)=="ball":
			outsides += 1
			chase += int(d.swing.mode!=0)
		balls_live += int(d.path!=null)
		longest = maxf(d.live.now,longest)
	var team := d.ump.book.teams
	if not s.finished or s.inning!=3 or s.version!=s.pitch_count[0]+s.pitch_count[1] or s.score!=[team[0].R,team[1].R]:
		errors.append([seed_value,mirror,"termination"])
	data.append([seed_value,int(mirror),id%2,s.winner,s.score[0],s.score[1],s.version,team[0].PA+team[1].PA,
		balls_live,foul,chase,outsides,snappedf(longest,.001)])

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var worker := int(args[0]) if args.size() else 0
	var workers := int(args[1]) if args.size()>1 else 1
	var count := int(args[2]) if args.size()>2 else 2
	elapsed = Time.get_ticks_msec()
	for i in range(worker,count,workers):
		game(i,false)
		game(i,true)
		if data.size()%10==0:
			print("P4_PROGRESS ",worker," ",data.size()," ",Time.get_ticks_msec()-elapsed)
	var dir := "res://.p4-captures/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var file := FileAccess.open(dir+"series-%d.json"%worker,FileAccess.WRITE)
	file.store_string(JSON.stringify({"games":data,"failures":errors}))
	print("P4_SERIES ",worker," ",data.size()," ",errors," milliseconds ",Time.get_ticks_msec()-elapsed)
	quit(0 if errors.is_empty() else 1)
