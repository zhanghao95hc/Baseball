## A4 laboratory. Presets supply only pitch and bat inputs. The very same
## simulation and umpire run for a human, a recorded swing and a CPU swing.
extends "res://simulation/practice.gd"
const Referee = preload("res://rules/umpire.gd")
const State = preload("res://rules/match_state.gd")
const Live = preload("res://simulation/live_play.gd")
const Roster = preload("res://simulation/roster.gd")
const AI = preload("res://simulation/opponent.gd")
const SLOTS := [0,3,4]
const DEMOS := [[Swing.NORMAL,.040,.034],[Swing.POWER,-.017,-.065],[Swing.POWER,0.0,.022]]
const FREE := 3
var scenario := 0
var repertoire := SLOTS.duplicate()
var assist := false
var horizontal := false
var auto_field := false
var allow_focus := true
var observation_noise := .0011
var match_state: State
var ump: Referee
var live: Live
var brain: AI
var sensor := RandomNumberGenerator.new()
var chooser := RandomNumberGenerator.new()
var prior := {}
var reading_ball := {}
var first := false
var row: Dictionary
var pitcher_row: Dictionary
var tap := INF
var mode := 0
var planned_bat := Vector3.ZERO
var decision_log := []
var settled := -1.0
var streams := []

func reset(choice: int, attacking: bool, seed_value := 0) -> void:
	scenario = choice
	batting = attacking
	match_state = State.new("A4")
	match_state.inning = 3
	match_state.side = 1
	match_state.score = [2,1]
	match_state.lines = [[2,1],[0,0],[0,0]]
	match_state.cursor = [3,3]
	match_state.bases = [13,0,11]
	match_state.outs = 1
	Roster.assign(match_state)
	ump = Referee.new(match_state)
	brain = AI.new()
	decision_log.clear()
	var source := seed_value if seed_value else int(Time.get_ticks_usec())
	sensor.seed = source+193
	chooser.seed = source+797
	rng.seed = source
	kind = 0
	first = scenario<FREE
	focus.unlimited = false
	aim = F.TARGET
	ready_pitch()

func ready_pitch() -> void:
	streams = [rng.state,chooser.state,sensor.state]
	row = match_state.players[match_state.batter()]
	pitcher_row = match_state.players[match_state.fielder("P")]
	kind = 0 if scenario<FREE else kind
	prepare(batting)
	live = Live.new(ump,not batting,brain.memory)
	tap = INF
	mode = 0
	settled = -1.0
	reading_ball = {}
	prior = {}
	focus.remaining = match_state.focus[match_state.side]
	live.throws.manual = not batting and not auto_field
	predict = false
	if scenario<FREE:
		state = READY
		pitch.planned = Vector3(.31,.394,F.FRONT) if first else Vector3(0,1.02,F.FRONT)
		pitch._fit(origin,1.0,pitcher_row.spin,pitcher_row.left,pitcher_row.vmax)
		if not first:
			var record: Array = DEMOS[scenario]
			mode = record[0]
			tap = pitch.contact_time-Swing.LEAD[mode]+record[1]
			planned_bat = pitch.contact-Vector3.UP*record[2]
			planned_bat.z = F.FRONT

func select(slot: int) -> void:
	if state not in [SELECT,AIM] or paused:
		return
	kind = posmod(slot,3)
	state = AIM

func cancel() -> void:
	if state==AIM:
		state = SELECT

func start(_retry := false) -> void:
	if paused or not ready():
		return
	if state==REVIEW:
		if ruling.get("status")=="retry":
			rng.state = streams[0]
			chooser.state = streams[1]
			sensor.state = streams[2]
			ready_pitch()
			return
		if match_state.finished or scenario<FREE:
			reset(scenario,batting)
			if scenario<FREE:
				_begin()
		else:
			ready_pitch()
		return
	if scenario==FREE:
		if not batting:
			if state==AIM:
				locked = aim
				state = CHARGE
			elif state==SELECT:
				select(kind)
			return
		var plan := brain.plan(match_state.balls,match_state.strikes,repertoire,row.left,pitcher_row.left,chooser)
		kind = repertoire.find(plan.kind)
		locked = plan.target
		power = plan.power
		reading = plan.reading
		throw_ball()
	else:
		_begin()

func continue_free() -> void:
	if not match_state.finished and state==REVIEW:
		scenario = FREE
		first = false
		ready_pitch()

func pitch_effects(_power: float) -> Dictionary:
	return {}

func swing_effects(_action: int) -> Dictionary:
	return {}

func throw_ball() -> void:
	if not batting:
		prior = brain.anticipate()
	pitch = Pitch.new()
	var stamina: float = match_state.stamina[1-match_state.side]/(70+.6*pitcher_row.endurance)
	pitch.execute(origin,repertoire[kind],locked,power,reading,rng.randi(),stamina,
		pitcher_row.control,pitcher_row.spin,pitcher_row.left,pitcher_row.vmax,pitch_effects(power))
	_begin()

func _observe() -> void:
	var end := floori((t-prior.latency)*120)+1
	if end<12:
		return
	# Copy an immutable past prefix across the observation boundary. Never pass
	# the pitch, future samples, intended target, RNG or controls to the batter.
	var visible := pitch.samples.slice(0,end)
	for i in visible.size():
		visible[i] += Vector3(sensor.randfn(0,observation_noise),sensor.randfn(0,observation_noise),sensor.randfn(0,.006))
	reading_ball = brain.read(visible,prior,row.left,sensor.randfn(0,1))
	if reading_ball.is_empty():
		return
	decision_log.append({"observed":visible,"prior":prior.duplicate(),"decision":reading_ball.duplicate()})
	if reading_ball.swings:
		tap = maxf(t,reading_ball.t0-Swing.LEAD[Swing.NORMAL])
		mode = Swing.NORMAL
		planned_bat = reading_ball.estimate

func _offer(action: int, at: float, point: Vector3) -> void:
	swing = Swing.new()
	if horizontal and batting and action!=Swing.BUNT:
		point.x = lerpf(point.x,pitch.contact.x,.25)
	swing.evaluate(action,at,point,pitch.contact_time,pitch.contact,pitch.incoming,
		row.left,row.contact,row.power,row.eye,assist and batting,swing_effects(action))

func concentrate(down: bool) -> void:
	if not down or allow_focus:
		super(down)

func attempt(action: int) -> void:
	if paused or not batting or scenario!=FREE or state!=PLAY or resolved or t>=pitch.contact_time or swing.mode!=Swing.TAKE:
		return
	if t<0 and action!=Swing.BUNT:
		set_notice("等投手出手")
		return
	_offer(action,t,aim)

func _resolve() -> void:
	focus.stop()
	resolved = true
	var packet := ump.ticket(Feed.ACTIONS[swing.mode],Feed.info(pitch,swing))
	packet.focus = focus.used
	packet.cost *= pitch.effort
	packet.steal = live.thief!=0
	if swing.hit:
		path = Flight.new()
		path.launch(pitch.contact,swing.exit_speed,swing.elevation,swing.rpm,swing.spray)
		live.contact(pitch,swing,path,packet)
		if not batting and scenario==0:
			# The defensive exercise replays the opposing runner's E input.
			# Hold until touch, just as for the human-controlled version.
			live.runners.select(3)
			live.runners.command(true,0)
		ruling = live.result
	elif live.thief:
		live.catch_steal(pitch,swing,packet)
		ruling = live.result
	else:
		ruling = ump.submit(packet,Feed.observations(pitch,swing,null))

func advance(seconds: float) -> void:
	if paused:
		return
	if state!=PLAY:
		super(seconds)
		return
	t += focus.advance(seconds,SPEEDS[pace])
	notice_left = maxf(0,notice_left-seconds)
	if not resolved:
		if not batting and scenario==FREE and reading_ball.is_empty():
			_observe()
		if tap<=t and swing.mode==Swing.TAKE and tap<pitch.contact_time:
			_offer(mode,tap,planned_bat)
		if t>=pitch.contact_time:
			if swing.mode==Swing.BUNT:
				_offer(Swing.BUNT,swing.pressed,aim)
			if swing.hit or t>=pitch.plate_time:
				_resolve()
	if not resolved:
		return
	if path or live.steal_play:
		while live.result.status=="live" and (live.tick+1)*Flight.DT<=t-live.start+.0000001:
			live.step()
		ruling = live.result
	if ruling.status=="live":
		return
	if settled<0:
		settled = t
		if ruling.status=="committed":
			brain.remember(pitch.kind,pitch.actual,row.left,swing.mode!=Swing.TAKE,swing.delta_ms)
	if t-settled>=(.72 if not path else .36):
		if first:
			first = false
			ready_pitch()
			_begin()
		else:
			state = REVIEW
