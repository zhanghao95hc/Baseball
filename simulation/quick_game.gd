## A2/A3, E2 and H2. Sides identify away/home. Player ids stay with their
## school, even after reversing the batting order of the two schools.
extends "res://simulation/duel.gd"
const TEAM := ["白岬","青汐"]
const LIN := [0,1,2]
const TRAIN := [[0,3,4,5,6,1,2],[0,1,2,5,6,3,4]]
# Fingertips measured at RELEASE on the mirrored P4 lineup. The interactive
# scene supplies its own rig measurement and QA checks the headless fixture.
const STANCE := Vector3(.519955635,1.84095633,-16.76329422)
var release_anchor: Vector3
const ZONE := [Vector2(0,.8),Vector2(-.16,.8),Vector2(.16,.8),Vector2(0,1.02),Vector2(0,.58)]
var player_side := 1
var school := 1
var brains := []
var master_seed: int
var recorded := []
var prefs := {}
var exercise := false
var pitch_side := 1
var mirrored := false
var settings_at_start := {}
var commands := []

func setup(team: int, side: int, options: Dictionary, source := 0, same_team := false) -> void:
	release_anchor = Vector3(absf(origin.x),origin.y,origin.z)
	school = team
	player_side = side
	mirrored = same_team
	prefs = options.duplicate(true)
	settings_at_start = prefs.duplicate(true)
	master_seed = source if source else int(Time.get_ticks_usec())
	observation_noise = .0011 if options.get("easy",false) else .00046
	brains = [AI.new(),AI.new()]
	for cpu in brains:
		cpu.level = 0 if prefs.get("easy",false) else 2 if prefs.get("strong",false) else 1
	chooser.seed = master_seed+797
	sensor.seed = master_seed+193
	rng.seed = master_seed
	scenario = FREE
	focus.unlimited = false
	first = false
	exercise = false
	kind = 0
	aim = F.TARGET
	pace = 0
	paused = false
	decision_log.clear()
	recorded.clear()
	commands.clear()
	_new_state()
	ready_pitch()

func _new_state() -> void:
	match_state = State.new("quick-%d"%master_seed)
	Roster.assign(match_state)
	if player_side!=school:
		match_state.teams.reverse()
		match_state.order.reverse()
		match_state.stamina.reverse()
	if mirrored:
		# Test-only symmetric lineups. Keep ids distinct across both dugouts.
		for i in 9:
			match_state.players[i+1] = match_state.players[11+i].duplicate()
		match_state.stamina = [110.8,110.8]
	ump = Referee.new(match_state)

func ready_pitch() -> void:
	if pitch_side!=match_state.side:
		aim = F.TARGET
		kind = 0
	pitch_side = match_state.side
	batting = player_side==pitch_side
	brain = brains[pitch_side]
	var pitcher: Dictionary = match_state.players[match_state.fielder("P")]
	origin = release_anchor
	if not pitcher.left:
		origin.x *= -1
	repertoire = SLOTS if pitcher.left else LIN
	assist = prefs.get("easy",false)
	horizontal = prefs.get("horizontal",false)
	allow_focus = prefs.get("focus",true)
	auto_field = prefs.get("auto",false)
	commands = []
	if not exercise:
		pace = 0
	super()
	rhythm = prefs.get("rhythm",true)
	if exercise:
		predict = prefs.get("predict",true)
		focus.unlimited = true
		focus.remaining = 2

func _resolve() -> void:
	super()
	if path and ruling.status=="live" and ruling.before.outs==2:
		# A caught ball would end the half, so no retouch is at stake.
		live._release()

func field_command(command: String) -> void:
	commands.append({"time":t,"command":command})

func advance(seconds: float) -> void:
	var was_pending := state==PLAY and settled<0
	super(seconds)
	if was_pending and settled>=0 and ruling.status=="committed":
		if exercise:
			var strike := Ball.pitch_call(pitch.actual,false)=="called_strike"
			group.append(swing)
			strikes += int(strike)
			offered += int(strike and swing.mode!=Swing.TAKE)
			chased += int(not strike and swing.mode!=Swing.TAKE)
			hits += int(swing.hit)
			return
		var receipt := ump.record(ruling.id)
		recorded.append({"pitch":pitch,"before":ruling.before,"ticket":receipt.ticket,
			"commands":commands.duplicate(true),"streams":streams.duplicate(),"rng":master_seed,
			"player_side":player_side,"team":school,"aim":aim,"turn":match_state.version})

func practice_pitch(pitcher_team: int, slot: int, area: int, speed: int, same: Pitch=null, tutorial := -1, batter_id := 0) -> void:
	school = 1-pitcher_team
	player_side = 0
	exercise = true
	_new_state()
	if batter_id:
		match_state.cursor[0] = match_state.order[0].find(batter_id)
	pace = speed
	kind = clampi(slot,0,2)
	ready_pitch()
	repertoire = TRAIN[pitcher_team]
	if same:
		pitch = same
		kind = repertoire.find(pitch.kind)
	else:
		var pos: Vector2 = ZONE[area]
		if slot>3:
			kind = slot-1
		elif slot==3:
			kind = chooser.randi_range(0,repertoire.size()-1)
			if area==0:
				pos = Vector2(chooser.randf_range(-.28,.28),chooser.randf_range(.36,1.19))
		if tutorial==2:
			pos = Vector2(0,.34)
		pitch.kind = repertoire[kind]
		pitch.planned = Vector3(pos.x,pos.y,F.FRONT)
		if pitch.kind==6:
			pitch.roll_seed = rng.randi()
		pitch._fit(origin,1.0,pitcher_row.spin,pitcher_row.left,pitcher_row.vmax)
	if tutorial>=0:
		rhythm = true
		predict = tutorial==1
	aim = F.TARGET

func start(retry := false) -> void:
	if exercise and state==READY and not paused:
		_begin()
		return
	super(retry)

func report() -> Dictionary:
	var turn := ump.book.turning_point()
	var selected: Dictionary = {} if turn.is_empty() else recorded[turn.pitch-1]
	return {"lines":match_state.lines.duplicate(true),"scores":match_state.score.duplicate(),
		"teams":match_state.teams.duplicate(),"winner":match_state.winner,"player":player_side,
		"summary":ump.book.teams.duplicate(true),"turn":turn,"sample":selected,
		"settings":settings_at_start.duplicate(true),"seed":master_seed}

func change_ends() -> bool:
	return not match_state.finished and pitch_side!=match_state.side

func _observe() -> void:
	super()
	if reading_ball.is_empty() or not reading_ball.swings:
		return
	# Commit to a power stroke on a hittable estimate before two strikes.
	# No true pitch data, score-dependent outcome adjustment or correction.
	# In a hitter's count, wait for a pitch near the middle. With two
	# strikes protect the edges. This decision only sees the estimate.
	var strikes_now := match_state.strikes
	var reach := [.135,.17,.24]
	var vertical := [.19,.235,.32]
	if absf(planned_bat.x)>reach[strikes_now] or absf(planned_bat.y-.80)>vertical[strikes_now]:
		tap = INF
		mode = Swing.TAKE
		reading_ball.swings = false
		reading_ball.reason = "take_edge"
		decision_log.back().decision = reading_ball.duplicate()
		return
	# Correct the upward bias of the early trajectory estimate. This constant
	# is fixed before the swing, for both teams, regardless of the score.
	planned_bat.y -= .017
	var middle := absf(planned_bat.x)<.22 and absf(planned_bat.y-.81)<.28
	if middle and (match_state.strikes<2 or row.power>=80):
		mode = Swing.POWER
		tap = maxf(t,reading_ball.t0-Swing.LEAD[mode])
		planned_bat.y -= .020
		decision_log.back().stroke = "power"
