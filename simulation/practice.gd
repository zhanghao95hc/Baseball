## F6 practice session. One clock for timing, trajectories and player poses.
## t is simulated seconds since release, negative during windup.
extends RefCounted

const Pitch = preload("res://simulation/pitch.gd")
const Swing = preload("res://simulation/swing.gd")
const Focus = preload("res://simulation/focus.gd")
const Flight = preload("res://simulation/batted_ball.gd")
const Feed = preload("res://simulation/pitch_events.gd")
const Ball = preload("res://rules/ball.gd")
const Play = preload("res://rules/play.gd")
const F = preload("res://field/dimensions.gd")
const SPEEDS := [1.0,.80,.65]
const GROUP := 10
enum { READY, SELECT, AIM, CHARGE, RETURNING, PLAY, REVIEW }

var batting := true
var state := READY
var kind := 0
var pace := 0
var predict := true
var rhythm := true
var paused := false
var aim := F.TARGET
var locked := F.TARGET
var power := 0.0
var reading := 1.0
var t := 0.0
var origin: Vector3
var windup: float
var rng := RandomNumberGenerator.new()
var pitch := Pitch.new()
var previous: Pitch
var focus := Focus.new()
var swing := Swing.new()
var path: Flight
var resolved := false
var strike_zone := false
var observations := []
var ruling := {}
var history: Array[Pitch] = []
var group: Array[Swing] = []
var strikes := 0
var offered := 0
var chased := 0
var hits := 0
var sequence := 0
var notice := ""
var notice_left := 0.0

func _init(release: Vector3, duration: float) -> void:
	origin = release
	windup = duration
	rng.randomize()
	prepare(true)

func set_notice(message: String) -> void:
	notice = message
	notice_left = .85

func ready() -> bool:
	return state in [READY, SELECT, AIM, REVIEW]

func prepare(as_batter: bool) -> void:
	batting = as_batter
	state = READY if batting else SELECT
	power = 0
	reading = 1
	notice_left = 0
	t = -windup
	swing = Swing.new()
	path = null
	resolved = false
	observations = []
	ruling = {}
	focus.next_pitch()
	pitch = Pitch.new()
	pitch.fixed(origin,kind)

func select(slot: int) -> void:
	if not ready() or paused:
		return
	kind = posmod(slot,Pitch.NAMES.size())
	prepare(batting)
	if not batting:
		state = AIM

func cancel() -> void:
	if state == AIM and not paused:
		prepare(false)

func start(retry := false) -> void:
	if paused or not ready():
		return
	if retry:
		if not previous:
			set_notice("先完成一球")
			return
		kind = previous.kind
		prepare(true)
		pitch = previous
	elif not batting:
		if state == REVIEW:
			select(kind)
		elif state == AIM:
			locked = aim
			state = CHARGE
		else:
			set_notice("请先选球种")
		return
	else:
		prepare(true)
	_begin()

func _begin() -> void:
	sequence += 1
	state = PLAY
	t = -windup
	if batting and group.size() == GROUP:
		group.clear()
		strikes = 0
		offered = 0
		chased = 0
		hits = 0

func throw_ball() -> void:
	pitch = Pitch.new()
	pitch.execute(origin,kind,locked,power,reading,rng.randi())
	_begin()

func press() -> void:
	if paused:
		return
	match state:
		CHARGE:
			state = RETURNING
		RETURNING:
			throw_ball()
		AIM, SELECT:
			start()
		PLAY:
			attempt(Swing.NORMAL)

func move_cursor(target: Vector3) -> void:
	if paused or not (state in [AIM,READY] or (state==PLAY and batting and not resolved and swing.mode in [Swing.TAKE,Swing.BUNT])):
		return
	aim = Vector3(clampf(target.x,-.50,.50),clampf(target.y,.15,1.55),F.FRONT)

func concentrate(down: bool) -> void:
	if not down:
		focus.stop()
	elif not paused and batting and state==PLAY and t>=0 and t<pitch.contact_time and not resolved:
		focus.start()

func attempt(mode: int) -> void:
	if paused or not batting or state != PLAY or resolved or t >= pitch.contact_time or swing.mode != Swing.TAKE:
		return
	if t < 0 and mode != Swing.BUNT:
		set_notice("等出手")
		return
	swing.evaluate(mode,t,aim,pitch.contact_time,pitch.contact,pitch.incoming)

func release_bunt() -> void:
	if not resolved and swing.mode == Swing.BUNT and t < pitch.contact_time:
		swing = Swing.new()

func rate() -> float:
	return Focus.RATE if focus.active > 0 else SPEEDS[pace]

func finish_at() -> float:
	if path:
		return pitch.contact_time + maxf(.90,path.flight_time+.52)
	return pitch.glove_time + .58

func advance(seconds: float) -> void:
	if paused:
		return
	notice_left = maxf(0,notice_left-seconds)
	if state == CHARGE:
		power = minf(1,power+seconds/Pitch.CHARGE)
		if power >= .999999:
			power = 1
			state = RETURNING
		return
	if state == RETURNING:
		reading = maxf(0,reading-seconds/Pitch.RETURN)
		if reading <= .000001:
			reading = 0
			throw_ball()
		return
	if state != PLAY:
		return
	t += focus.advance(seconds,SPEEDS[pace])
	if absf(t)<.000001:
		t = 0
	if not resolved and t >= pitch.contact_time:
		if swing.mode == Swing.BUNT:
			swing.evaluate(Swing.BUNT,swing.pressed,aim,pitch.contact_time,pitch.contact,pitch.incoming)
		if swing.hit or t >= pitch.plate_time:
			_resolve()
	if resolved and t >= finish_at():
		t = finish_at()
		state = REVIEW

func _resolve() -> void:
	resolved = true
	notice_left = 0
	focus.stop()
	previous = pitch
	strike_zone = Ball.pitch_call(pitch.actual,false,pitch.actual.y<=F.RADIUS)=="called_strike"
	if swing.hit:
		path = Flight.new()
		path.launch(pitch.contact,swing.exit_speed,swing.elevation,swing.rpm,swing.spray)
	observations = Feed.observations(pitch,swing,path)
	# A practice pitch has no defenders or official score. Use the same C2/C3
	# reducer and keep unresolved fair balls live until P3 supplies field events.
	var initial := {"bases":[0,0,0],"outs":0,"strikes":0,"balls":0,"batter":1,
		"inning":1,"innings":3,"side":0,"score":[0,0]}
	ruling = Play.new(initial,{"action":Feed.ACTIONS[swing.mode],"steal":false}).evaluate(observations)
	history.push_front(pitch)
	if history.size()>3:
		history.pop_back()
	if not batting:
		return
	group.append(swing)
	strikes += int(strike_zone)
	offered += int(strike_zone and swing.mode != Swing.TAKE)
	chased += int(not strike_zone and swing.mode != Swing.TAKE)
	if swing.hit:
		hits += 1

func stats() -> Dictionary:
	var times: Array[float] = []
	var diff := Vector2.ZERO
	var attempts := offered+chased
	for cmd in group:
		if cmd.mode != Swing.TAKE:
			diff += cmd.diff
		if cmd.mode in [Swing.NORMAL,Swing.POWER]:
			times.append(cmd.delta_ms)
	times.sort()
	var mid := floori(times.size()*.5)
	var balls := group.size()-strikes
	return {"strike":ratio(offered,strikes),"hold":ratio(balls-chased,balls),"contact":ratio(hits,attempts),
		"median": "—" if times.is_empty() else "%+.0f ms"%((times[mid]+times[times.size()-mid-1])*.5),
		"bias":"—" if attempts==0 else "%+.1f / %+.1f cm"%[diff.x/attempts,diff.y/attempts]}

static func ratio(n: int, total: int) -> String:
	return "—" if total==0 else "%.0f%%"%(100.0*n/total)
