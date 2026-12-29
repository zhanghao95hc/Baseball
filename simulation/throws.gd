## D2/D5. ETA ranks choices only. A real throw needs possession, a receiver,
## a flight and (for a free runner) a subsequent tag in reach.
extends RefCounted
const D = preload("res://simulation/fielding.gd")
const Paths = preload("res://simulation/basepaths.gd")
const E = Paths.E
const BAG = D.BAG
const DRAG := .0048
const TAG := .15
var field: D
var paths: Paths
var before: Dictionary
var manual: bool
var owner := 0
var request := 0
var target := 0
var suggestion := 0
var recommendation := {}
var held := 0.0
var guard := 0
var checked := false
var leg := {}
var send := {}
var logbook := []
var ball := Vector3.ZERO
var grip := Vector3.ZERO
var outs := 0

func _init(defense: D, runners: Paths, snapshot: Dictionary, controlled: bool) -> void:
	field = defense
	paths = runners
	before = snapshot
	manual = controlled
	outs = before.outs

func choose(base: int) -> void:
	if base in [guard,target,request]:
		return
	request = base

func control(uid: int, p: Vector3, t: float, base := 0) -> void:
	owner = uid
	ball = p
	grip = p
	held = t
	guard = base
	checked = false
	var man: Dictionary = field.men[uid]
	man.receive = t
	man.task = "guard" if base else "hold"
	man.goal = BAG[base] if base else man.pos
	target = 0

static func airtime(distance: float, speed: float) -> float:
	# Integrate dv/dt = -k v² along the ground projection. Adjust the
	# release angle for the low arc, including vertical drop on long throws.
	var flat_time := (exp(distance*DRAG)-1)/(DRAG*speed)
	var seconds := flat_time
	for i in 3:
		seconds = flat_time/sqrt(maxf(.55,1-pow(4.905*seconds/speed,2)))
	return seconds

func route(uid: int, source: Vector3, when: float, base: int, t: float, use_relay := true) -> Dictionary:
	var m: Dictionary = field.men[uid]
	var goal: Vector3 = BAG[base]
	var distance := source.distance_to(goal)
	var who: int = field.cover[base]
	var foot := distance<2.7 or who==uid
	var touch := when+D.R.travel(maxf(0,distance-.16),m.top)
	if foot:
		return {"time":touch,"via":0,"receiver":uid,"foot":true}
	var ready := D.arrival(field.men[who],goal,t,.15)
	var direct := maxf(ready,when+m.turn+airtime(distance,m.arm))
	var via := 0
	if use_relay and distance>48 and field.relay and field.relay not in [uid,who]:
		var r: Dictionary = field.men[field.relay]
		var mid: Vector3 = r.goal
		var first := maxf(D.arrival(r,mid,t),when+m.turn+airtime(source.distance_to(mid),m.arm))
		var finish := maxf(ready,first+r.turn+airtime(mid.distance_to(goal),r.arm))
		if finish<direct:
			direct = finish
			via = r.id
	return {"time":direct,"via":via,"receiver":who,"foot":false}

func eta(base: int, t: float, forced: bool) -> float:
	if owner:
		return route(owner,field.men[owner].pos,maxf(held,t),base,t).time+(0 if forced else TAG)
	if not leg.is_empty():
		return leg.end+(0 if base==target else .32+airtime(BAG[target].distance_to(BAG[base]),32))+(0 if forced else TAG)
	if field.primary:
		return route(field.primary,field.intercept,field.expected,base,t).time+(0 if forced else TAG)
	return INF

func rank(t: float) -> Dictionary:
	var uid := owner if owner else field.primary
	if not uid:
		return {}
	var source: Vector3 = field.men[uid].pos if owner else field.intercept
	var start := maxf(held,t) if owner else field.expected
	var options := []
	var certain := false
	for r in paths.men.values():
		if r.status!="on" or (not r.away and not r.queued and not r.forced):
			continue
		if paths.locked and r.origin and not r.queued:
			continue
		var base: int = r.to if r.away else r.base+1
		if not base or (guard==base and checked):
			continue
		var route_to := route(uid,source,start,base,t)
		var margin: float = Paths.eta(r,t)-route_to.time-(0 if r.forced else TAG)
		var probability := clampf(.5+margin/.8,0,1)
		var value := 1.0
		if base==4:
			value += 1.5
			if before.side==1 and before.inning>=before.innings and before.score[1]>=before.score[0]:
				value += 3
		if base>1 and r.forced and outs<2 and paths.men[paths.batter].status=="on":
			var next := route(route_to.receiver,BAG[base],route_to.time,1,t,false)
			if next.time<Paths.eta(paths.men[paths.batter],t):
				value += .6
				# A force for the third out also prevents a run which
				# crosses the plate while the second throw is in flight.
				if outs==1:
					for lead in paths.men.values():
						if lead.to==4 and lead.status!="out":
							value += 1.5
							break
		var safe: bool = r.forced and probability>=.9999
		certain = certain or safe
		options.append({"base":base,"margin":margin,"p":probability,"value":value,"certain":safe})
	var best := {}
	var high := -INF
	for option in options:
		if certain and outs>=2 and not option.certain:
			continue
		var score: float = option.p*option.value
		if certain and not option.certain:
			score -= .5
		if field.positions.P>10 and option.certain:
			score += .10
		if score>high or (score==high and option.margin>best.margin):
			best = option
			high = score
	return best

func _plan(base: int, t: float, allow_relay := true) -> void:
	var m: Dictionary = field.men[owner]
	var chosen := route(owner,m.pos,t,base,t,allow_relay)
	if chosen.foot:
		m.goal = BAG[base]
		m.task = "guard"
		guard = base
		checked = false
		return
	target = base
	var who: int = chosen.via if chosen.via else chosen.receiver
	var receiver: Dictionary = field.men[who]
	var goal: Vector3 = receiver.goal if chosen.via else BAG[base]
	receiver.goal = goal
	receiver.task = "relay" if chosen.via else "cover"
	var dur := airtime(m.pos.distance_to(goal),m.arm)
	m.goal = m.pos
	m.face = m.pos.direction_to(goal)
	m.task = "wind"
	send = {"receiver":who,"at":maxf(t+m.turn,D.arrival(receiver,goal,t)-dur),
		"duration":dur,"via":chosen.via,"goal":goal,"base":base}
	guard = 0

func _launch(t: float, start: float, events: Array) -> void:
	var m: Dictionary = field.men[owner]
	var from: Vector3 = m.pos+Vector3.UP*1.58
	var to: Vector3 = send.goal+Vector3.UP*(1.18 if send.via else .92)
	var details := {"receiver":send.receiver,"relay":send.via!=0}
	if target!=1 and not send.via:
		details.first_eta = start+route(owner,m.pos,t-m.turn,1,t).time
	events.append(E.at(t+start,"throw",owner,target,from,details))
	logbook.append({"from":owner,"to":send.receiver,"base":target,"via":send.via,"time":t})
	leg = {"start":t,"end":t+send.duration,"from":from,"to":to,"receiver":send.receiver,
		"via":send.via,"distance":m.pos.distance_to(send.goal)}
	send = {}
	m.release = t
	m.task = "back"
	ball = from
	owner = 0

func _receive(t: float, start: float, events: Array) -> void:
	var duration: float = leg.end-leg.start
	var f := clampf((t-leg.start)/duration,0,1)
	var k: float = DRAG*leg.distance
	var fraction := log(1+f*(exp(k)-1))/maxf(.0001,k)
	ball = leg.from.lerp(leg.to,fraction)
	ball.y += 4.905*duration*duration*f*(1-f)
	if f<1:
		return
	var receiver: Dictionary = field.men[leg.receiver]
	if D.flat(ball).distance_to(receiver.pos)>D.REACH:
		receiver.goal = D.flat(ball)
		return
	var onward := target
	var relay: bool = leg.via!=0
	control(receiver.id,ball,t,0 if relay else target)
	events.append(E.at(t+start,"control",owner,0,ball))
	leg = {}
	if relay:
		_plan(request if request else onward,t,false)
		request = 0

func _protect(t: float, start: float, events: Array) -> bool:
	var m: Dictionary = field.men[owner]
	if m.pos.distance_to(BAG[guard])>.16:
		return true
	if not checked:
		events.append(E.at(t+start,"step",owner,guard,m.pos))
		checked = true
		return true
	for runner in paths.men.values():
		if runner.status!="on" or not runner.away or runner.to!=guard:
			continue
		if t>=held+TAG and runner.pos.distance_to(m.pos)<=.80:
			events.append(E.at(t+start,"tag",owner,runner.id,runner.pos+Vector3.UP*.68))
			m.task = "tag"
			m.face = m.pos.direction_to(runner.pos)
			ball = runner.pos+Vector3.UP*.68
		return true
	return false

func tick(t: float, start: float, events: Array) -> void:
	if not leg.is_empty():
		_receive(t,start,events)
		if not owner:
			return
	if not owner:
		return
	var m: Dictionary = field.men[owner]
	ball = grip.lerp(m.pos+Vector3.UP*1.18,smoothstep(0,.18,t-held))
	if not send.is_empty():
		if t>=send.at:
			_launch(t,start,events)
		return
	if guard and _protect(t,start,events) and not request:
		return
	recommendation = rank(t)
	suggestion = recommendation.get("base",0)
	if request:
		_plan(request,t)
		request = 0
	elif manual and t<held+.35:
		return
	elif suggestion:
		_plan(suggestion,t)
	elif not guard and t>=held+.35 and m.pos.length()>48:
		var protect := 2
		for lead in paths.men.values():
			if lead.base==3 and lead.status=="on":
				protect = 4
		_plan(protect,t)

func busy() -> bool:
	return not send.is_empty() or not leg.is_empty() or (guard and not checked) or request!=0
