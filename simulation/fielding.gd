## D1/D2. All distances here are horizontal metres. No access to pitch selection.
extends RefCounted
const F = preload("res://field/dimensions.gd")
const R = preload("res://simulation/roster.gd")
const Flight = preload("res://simulation/batted_ball.gd")
const BAG := [Vector3.ZERO,F.FIRST,F.SECOND,F.THIRD,Vector3.ZERO]
const START := {"P":Vector3(0,0,-16.8),"C":Vector3(0,0,.9),
	"1B":Vector3(21,0,-22),"2B":Vector3(11,0,-33),"3B":Vector3(-21,0,-22),
	"SS":Vector3(-11,0,-33),"LF":Vector3(-42,0,-59),"CF":Vector3(0,0,-78),"RF":Vector3(42,0,-59)}
const REACH := .75
const DT := Flight.DT
var men := {}
var positions := {}
var cover := [0,0,0,0,0]
var primary := 0
var relay := 0
var intercept := Vector3.ZERO
var expected := INF
var margin := -INF
var shifted := false
var in_close := false
var acrobat := 0
var offer_point := Vector3.ZERO
var offer_time := 0.
var jumping := false
var extension := 0.0
var pressed_at := -1.0
var landed := false
var failed := false

# D2. The prompt forecasts reach, not a catch. The actual overlap still
# comes from the swept glove and can miss or be preempted by a teammate.
func opportunity(path: Flight, tick: int, bonus: float) -> String:
	if not primary or acrobat or not path or path.flight_time<0:
		return ""
	var m: Dictionary = men[primary]
	var end := mini(path.samples.size(),mini(tick+56,ceili(path.flight_time*120)))
	for i in range(tick+1,end,3):
		if i*DT<m.ready: continue
		var p := path.samples[i]
		var height := p.y-F.elevation(m.pos)
		var gap := flat(p).distance_to(m.pos)
		var reach: float = (i-tick)*DT*m.top
		if height>2.90+F.RADIUS or gap>reach+REACH+1.2+bonus: continue
		var high := height>2.25+F.RADIUS
		var radius := REACH if high else REACH+1.2+bonus
		if not high and gap<=REACH: continue
		if arrival(m,flat(p),tick*DT,radius)>i*DT: continue
		offer_time = i*DT
		offer_point = flat(p)
		return "jump" if high else "dive"
	return ""

func stretch(kind: String, now: float, bonus: float) -> void:
	acrobat = primary
	jumping = kind=="jump"
	extension = .65 if jumping else 1.2+bonus
	pressed_at = now
	men[acrobat].goal = offer_point

func update_attempt(now: float, caught_by := 0) -> void:
	if not acrobat or landed or failed: return
	if caught_by==acrobat:
		landed = true
	elif now-pressed_at>.48 or caught_by:
		failed = true
		var m: Dictionary = men[acrobat]
		m.ready = now+.85
		m.v = 0.


static func flat(p: Vector3) -> Vector3:
	return Vector3(p.x,0,p.z)

func _init(state, history: Array) -> void:
	in_close = state.inning==state.innings and state.score[0]==state.score[1] and state.bases[2]!=0 and state.outs<2
	shifted = history.size()>=2 and history[0].swung and history[1].swung and history[0].timing<0 and history[1].timing<0
	for role in START:
		var uid: int = state.fielder(role)
		var row: Dictionary = state.players[uid]
		var p: Vector3 = START[role]
		if in_close and role in ["1B","3B"]:
			p = p.move_toward(Vector3.ZERO,3)
		if shifted and role in ["LF","CF","RF"]:
			p.x += 3 if state.players[state.batter()].left else -3
		positions[role] = uid
		men[uid] = {"id":uid,"role":role,"pos":p,"was":p,"goal":p,"task":"ready",
			"v":0.0,"top":R.speed(row),"arm":R.arm(row),"turn":R.turn(row),"steps":0.0,
			"ready":R.reaction(row),"face":p.direction_to(Vector3.ZERO),"receive":-100.0,"release":-100.0}
	cover = [0,positions["1B"],positions["2B"],positions["3B"],positions.C]

static func arrival(m: Dictionary, goal: Vector3, now: float, radius := 0.0) -> float:
	var span: Vector3 = goal-m.pos
	if span.length()<=radius:
		return maxf(now,m.ready)
	var turn := .5*(1.0-clampf(m.face.dot(span.normalized()),-1,1))
	var setup: float = maxf(m.ready-now,0)+turn*.12
	return now+setup+R.travel(span.length()-radius,m.top,m.v*(1-turn))

# Search only catchable heights. A stopped ball can still be picked up after
# the final physics sample. A catch is never issued from this prediction.
func _candidate(m: Dictionary, path: Flight, tick: int) -> Dictionary:
	var now := tick*DT
	var pts := path.samples
	var last := pts.size()-1
	var start := maxi(tick,ceili(m.ready*120))
	for i in range(start,last+1):
		var p := pts[i]
		if p.y>2.25+F.RADIUS+.254:
			continue
		var q := flat(p)
		if q.distance_squared_to(m.pos)>pow((i*DT-now)*m.top+REACH,2):
			continue
		if p.y-F.elevation(p)>2.25+F.RADIUS:
			continue
		var eta := arrival(m,q,now,REACH)
		if eta<=i*DT:
			return {"time":i*DT,"pos":q,"margin":i*DT-eta}
	var end := flat(pts[last])
	return {"time":maxf(last*DT,arrival(m,end,now,REACH)),"pos":end,"margin":-INF}

func track(path: Flight, tick: int) -> void:
	var options := {}
	var best := 0
	for m in men.values():
		var option := _candidate(m,path,tick)
		options[m.id] = option
		if not best or option.time<options[best].time or (option.time==options[best].time and option.margin>options[best].margin):
			best = m.id
	if acrobat and not failed and not landed:
		primary = acrobat
	elif not primary or options[best].time<=options[primary].time-.25:
		primary = best
	intercept = offer_point if acrobat and not failed and not landed and tick*DT<=offer_time else options[primary].pos
	expected = options[primary].time
	margin = options[primary].margin
	_assign()

func _assign() -> void:
	var role: String = men[primary].role
	for m in men.values():
		m.task = "back"
		m.goal = m.pos
	relay = 0
	var middles := [positions.SS,positions["2B"]]
	if men[middles[0]].pos.distance_to(intercept)>men[middles[1]].pos.distance_to(intercept):
		middles.reverse()
	if role in ["LF","CF","RF"]:
		relay = middles[0]
		men[relay].task = "relay"
		men[relay].goal = intercept*.52
	var second: int = middles[1] if middles[0] in [primary,relay] else middles[0]
	cover = [0,positions.P if role=="1B" else positions["1B"],second,
		positions.SS if role=="3B" else positions["3B"],positions.P if role=="C" else positions.C]
	if role=="3B":
		cover[2] = positions["2B"]
	for base in range(1,5):
		var m: Dictionary = men[cover[base]]
		m.goal = BAG[base]
		m.task = "cover"
	for wing in ["LF","CF","RF"]:
		var helper: Dictionary = men[positions[wing]]
		if helper.id!=primary and helper.pos.distance_to(intercept)<62:
			helper.goal = intercept+intercept.normalized()*6
	men[primary].goal = intercept
	men[primary].task = "chase"

func move(now: float) -> void:
	for m in men.values():
		m.was = m.pos
		if now<m.ready or m.pos.is_equal_approx(m.goal):
			m.v = 0.0
			continue
		var forward: Vector3 = m.pos.direction_to(m.goal)
		var turn: float = m.face.dot(forward)
		if turn<.6:
			m.ready = now+.06*(1-turn)
			m.v *= maxf(0,turn)
			m.face = forward
			continue
		m.face = forward
		m.v = minf(m.top,m.v+m.top*DT/R.ACCEL)
		m.pos = m.pos.move_toward(m.goal,m.v*DT)
		m.steps += m.pos.distance_to(m.was)

# Earliest intersection between the moving glove cylinder and the swept ball.
# A ground scoop includes the ball sitting on the dirt beneath the glove lip.
func sweep(prev: Vector3, next: Vector3, now: float) -> Dictionary:
	var closest := 2.0
	var uid := 0
	for m in men.values():
		if now<m.ready:
			continue
		var a := flat(prev)-Vector3(m.was)
		var b := flat(next)-Vector3(m.pos)
		var d := b-a
		var extending: bool = acrobat==m.id and not failed and not landed and now-pressed_at<=.48
		var reach := REACH+(extension if extending and not jumping else 0.)
		var c := a.length_squared()-reach*reach
		var enter := 0.0
		if c>0:
			var det := pow(a.dot(d),2)-d.length_squared()*c
			if det<0 or d.is_zero_approx():
				continue
			enter = (-a.dot(d)-sqrt(det))/d.length_squared()
			if enter<0 or enter>1:
				continue
		var ceiling := 2.25+F.elevation(m.pos)+F.RADIUS+(.65 if extending and jumping else 0.)
		if prev.y>ceiling:
			if next.y>ceiling:
				continue
			enter = maxf(enter,(prev.y-ceiling)/(prev.y-next.y))
		if enter>=closest or (a+d*enter).length_squared()>reach*reach+.00001:
			continue
		var y := lerpf(prev.y,next.y,enter)-F.elevation(m.pos)
		if y>ceiling-F.elevation(m.pos)+.00001 or y<minf(.08-F.RADIUS,F.RADIUS)-.003:
			continue
		closest = enter
		uid = m.id
	return {} if not uid else {"id":uid,"part":closest,"pos":prev.lerp(next,closest)}
