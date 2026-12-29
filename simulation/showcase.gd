## P5 rulesets build on the P4 game. The standard game retains its P4
## balance and lineups. A challenge changes the starting state, not results.
extends "res://simulation/quick_game.gd"
const Situations = preload("res://simulation/situations.gd")
const Talents = preload("res://simulation/talents.gd")
const Tape = preload("res://simulation/highlight.gd")
const CHALLENGE_DRIVE := 4.0
var chapter := -1
var result := {}
var talents := Talents.new()
var tape: Tape
var prompt := ""
var stealing := false
var features := false
var branch_log := []
var ai_cut := ""
var derby := false
var bombs := 0
var best := 0.
var total := 0.
var distances := []
var last_distance := 0.
var invalid_delivery := false
var ability_log := []

func challenge(index: int, options: Dictionary, source := 0) -> void:
	chapter = index
	result.clear()
	branch_log.clear()
	ability_log.clear()
	talents = Talents.new()
	talents.debut = index==4
	var params := options.duplicate(true)
	params.features = true
	setup(1,1,params,source if source else Situations.SEEDS[index])

func _new_state() -> void:
	if chapter<0:
		super()
	else:
		match_state = Situations.build(chapter,master_seed)
		ump = Referee.new(match_state)
	features = prefs.get("features",false) and not exercise
	talents.enabled = features

func ready_pitch() -> void:
	super()
	tape = null
	prompt = ""
	ai_cut = ""
	if chapter in [0,2] and not exercise:
		repertoire = [0,5,6]
	stealing = can_steal() and not batting and match_state.strikes==0 and match_state.balls==0 and match_state.players[match_state.bases[0]].speed>=80
	if features and match_state.inning>=match_state.innings:
		var side := 1-player_side
		var choices := talents.options(match_state,side)
		if choices.size() and awaken(side,choices[0]):
			ai_cut = choices[0]

func can_steal() -> bool:
	return features and not exercise and match_state.bases[0]!=0 and not match_state.bases[1] and state in [SELECT,AIM,READY]

func toggle_steal() -> bool:
	if not batting or not can_steal() or paused: return false
	stealing = not stealing
	field_command("steal" if stealing else "hold")
	return true

func awaken(side: int, which: String) -> bool:
	if state not in [SELECT,AIM,READY] or not talents.awaken(match_state,side,which):
		return false
	ability_log.append({"side":side,"pitch":match_state.version+1,"ability":which})
	field_command("awaken:"+which)
	return true

func pitch_effects(strength: float) -> Dictionary:
	return talents.pitching(match_state,strength)

func swing_effects(action: int) -> Dictionary:
	var fx := talents.hitting(match_state,action)
	# B3 tuning for both lineups in the five challenges. No conditional
	# scoring change. A barrel at the right angle can clear the centre wall.
	if chapter>=0: fx.drive = CHALLENGE_DRIVE+fx.get("drive",0.)
	return fx

func _begin() -> void:
	super()
	if exercise: return
	if stealing: live.thief = match_state.bases[0]
	if talents.active[1-pitch_side]=="guard":
		for man in live.field.men.values(): man.ready = maxf(0.,man.ready-.08)
	tape = Tape.new(self)

func _bonus() -> float:
	return .35 if live.field.primary==11 and not talents.wind_used else 0.

func stretch() -> bool:
	if paused or prompt=="" or not path or live.acquired or live.field.acrobat:
		return false
	var bonus := _bonus() if prompt=="dive" else 0.
	live.field.stretch(prompt,live.now,bonus)
	if bonus>0: talents.wind_used = true
	field_command(prompt)
	prompt = ""
	return true

func advance(seconds: float) -> void:
	if paused: return
	var pending := state==PLAY and settled<0
	if pending and live.thief and not resolved:
		live.lead_off(minf(pitch.contact_time if swing.hit else pitch.glove_time,t+seconds)+windup)
	super(seconds)
	if not pending: return
	if features and path and not live.acquired and settled<0:
		if live.tick%3==0:
			prompt = live.field.opportunity(path,live.tick,_bonus())
			if prompt!="" and (batting or auto_field) and live.field.offer_time-live.now>=.12:
				stretch()
	else:
		prompt = ""
	if settled<0:
		if tape: tape.capture(self)
		return
	if ruling.status!="committed": return
	if derby:
		_finish_derby_pitch()
	elif not exercise:
		if tape:
			tape.seal(self)
			recorded[-1].tape = tape
		talents.finish(ruling,swing.hit)
		if chapter>=0:
			if ruling.call not in branch_log: branch_log.append(ruling.call)
			result = Situations.verdict(chapter,match_state,ruling)
			if not result.is_empty():
				result.options = {"easy":assist,"strong":brain.level==2,"horizontal":horizontal,"focus":allow_focus,"auto":auto_field}

func start_derby(options: Dictionary, source := 0) -> void:
	derby = true
	var params := options.duplicate(true)
	params.features = false
	params.strong = false
	params.focus = params.get("easy",false)
	params.horizontal = params.get("easy",false)
	params.predict = params.get("easy",false)
	setup(1,0,params,source)
	next_machine_ball()

func next_machine_ball() -> void:
	practice_pitch(0,0,0,0,null,-1,14)
	var target := Vector3(chooser.randf_range(-.185,.185),chooser.randf_range(.58,1.02),F.FRONT)
	pitch.execute(origin,0,target,.78,.35,rng.randi(),1.,80.,50.,true,140.)
	invalid_delivery = not Ball.Zone.contains(pitch.actual)
	last_distance = 0.

func _finish_derby_pitch() -> void:
	if invalid_delivery:
		# This is a machine fault, never consume a valid attempt.
		group.pop_back()
		return
	if swing.hit:
		var free := Flight.new()
		free.launch(pitch.contact,swing.exit_speed,swing.elevation,swing.rpm,swing.spray,false)
		last_distance = Flight.distance(free.landing)
		if ruling.call=="home_run": bombs += 1
		if ruling.call!="foul" and not (ruling.caught and not ruling.fair):
			best = maxf(best,last_distance)
			total += last_distance
	distances.append(last_distance)

func score_row() -> Dictionary:
	return {"homers":bombs,"best":roundi(best*1000),"total":roundi(total*1000)}
