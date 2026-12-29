## P3. Fixed 120 Hz contact-to-dead-ball coordinator. Only the P2 umpire
## can give possession, remove a runner from play, end a pitch or score it.
extends RefCounted
const D = preload("res://simulation/fielding.gd")
const Bases = preload("res://simulation/basepaths.gd")
const Throws = preload("res://simulation/throws.gd")
const Feed = preload("res://simulation/pitch_events.gd")
const Umpire = preload("res://rules/umpire.gd")
const E = Bases.E
var ump: Umpire
var field: D
var runners: Bases
var throws: Throws
var flight: D.Flight
var ticket: Dictionary
var result := {}
var pending := []
var trace := []
var now := 0.0
var tick := 0
var start: float
var acquired := false
var ball := Vector3.ZERO
var last_event := 0.0
var last_motion := 0.0
var first_touch := -1.0
var rolling := false
var thief := 0
var steal_play := false

# D3. The runner takes off with the windup. Crossing events are in the
# umpire's release clock. The physical lead survives into contact.
func lead_off(elapsed: float) -> void:
	if not thief:
		return
	var r: Dictionary = runners.men[thief]
	r.away = true
	r.to = 2
	r.risk = "盗垒"
	var accel := D.R.ACCEL
	r.v = r.top*minf(1,elapsed/accel)
	r.steps = .5*r.v*elapsed if elapsed<accel else r.top*(elapsed-.5*accel)
	r.pos = Vector3(D.BAG[1]).move_toward(D.BAG[2],r.steps)

func catch_steal(pitch, swing, packet: Dictionary) -> void:
	ticket = packet
	start = pitch.glove_time
	var events := [E.at(0,"leave",thief)]
	events.append_array(Feed.observations(pitch,swing,null))
	_submit(events)
	if result.status!="live":
		return
	# A walk or third out would already have closed this transaction.
	steal_play = true
	acquired = true
	ball = pitch.position_at(start)
	var catcher: int = field.positions.C
	field.primary = catcher
	var receiver: int = field.positions["2B"]
	field.cover[2] = receiver
	field.men[receiver].goal = D.BAG[2]
	field.men[receiver].task = "cover"
	for m in runners.men.values():
		m.forced = false
		if m.id==runners.batter and m.status=="on":
			m.status = "idle"
	runners.release(0,false)
	throws.control(catcher,ball,0)
	if not throws.manual:
		throws.choose(2)
	_submit([E.at(start,"control",catcher,0,ball)])

func _init(referee: Umpire, manual: bool, memory: Array) -> void:
	ump = referee
	field = D.new(ump.state,memory)
	runners = Bases.new(ump.state)
	throws = Throws.new(field,runners,ump.state.snapshot(),manual)

func contact(pitch, swing, path, packet: Dictionary) -> void:
	start = pitch.contact_time
	ticket = packet
	flight = path
	ball = pitch.contact
	pending = E.normalize(Feed.observations(pitch,swing,path))
	field.track(path,0)
	if field.men[field.primary].role not in ["LF","CF","RF"] and field.expected<path.flight_time:
		pending[0].data.infielder_margin = field.margin
	runners.start()
	var first := [pending.pop_front()]
	if thief:
		first.push_front(E.at(0,"leave",thief))
	_submit(first)

func _submit(events: Array) -> void:
	if events.is_empty():
		return
	trace.append_array(events)
	result = ump.submit(ticket,events)
	if result.status!="invalid":
		runners.update(result)
		throws.outs = result.before.outs+result.outs.size()
	for e in events:
		if e.type!="check":
			last_event = maxf(last_event,e.time-start)

func _release() -> void:
	runners.release(now,result.caught)
	if thief and result.caught and runners.men[thief].status=="on":
		var lead: Dictionary = runners.men[thief]
		lead.queued = false
		lead.hold = true
		lead.retouch = true
		runners._turn(lead,1,now)
	for m in runners.men.values():
		if m.status=="on" and m.origin>0:
			var margin := throws.eta(m.base+1,now,m.forced)-Bases.eta(m,now)
			runners.consider(m,margin,result.caught)

func _loose(events: Array) -> void:
	var next := flight.position_at(now)
	var hit := field.sweep(ball,next,now)
	field.update_attempt(now,hit.get("id",0))
	var cutoff: float = now if hit.is_empty() else now-D.DT*(1-hit.part)
	while not pending.is_empty() and pending[0].time<=start+cutoff+.0000001:
		var event: Dictionary = pending.pop_front()
		events.append(event)
		if event.type in ["ground","wall"]:
			rolling = true
	ball = next
	if hit.is_empty():
		return
	acquired = true
	first_touch = cutoff
	ball = hit.pos
	throws.control(hit.id,ball,cutoff)
	events.append(E.at(start+cutoff,"control",hit.id,0,ball))
	pending.clear()

func step() -> void:
	if result.status!="live":
		return
	tick += 1
	now = tick*D.DT
	var events := []
	var old_ball := ball
	if not acquired and tick%6==0:
		field.track(flight,tick)
		throws.recommendation = throws.rank(now)
		throws.suggestion = throws.recommendation.get("base",0)
	field.move(now)
	runners.move(now,start,events)
	if not acquired:
		_loose(events)
	else:
		throws.tick(now,start,events)
		ball = throws.ball
	if not ball.is_equal_approx(old_ball):
		last_motion = now
	else:
		for m in field.men.values():
			if not m.was.is_equal_approx(m.pos):
				last_motion = now
				break
		for r in runners.men.values():
			if r.status=="on" and r.away and r.v>0 and now>=r.wait:
				last_motion = now
	if events.is_empty() and now-last_event>=.6 and tick%6==0:
		var busy := throws.busy() or not acquired
		for r in runners.men.values():
			if r.status=="on" and (r.away or r.queued):
				busy = true
		if not busy:
			events.append(E.at(start+now,"check"))
		elif now-last_event>=5:
			# Compact the positions into a single real movement event for
			# the watchdog. A stuck queue alone must never refresh its clock.
			if last_motion>last_event:
				events.append(E.at(start+last_motion,"motion"))
			else:
				events.append(E.at(start+now,"check",0,0,ball,{"pending":true}))
	_submit(events)
	if result.status!="live":
		return
	if runners.locked and (rolling or acquired):
		_release()
	if not runners.locked and not steal_play:
		for event in events:
			if event.type=="arrive" and event.target<4:
				var m: Dictionary = runners.men[event.actor]
				if m.status=="on" and not m.hold and not m.queued:
					var lead := throws.eta(m.base+1,now,false)-Bases.eta(m,now)
					if lead>=.45 and not runners._blocked(m):
						runners.consider(m,lead,result.caught)
	if not runners.locked and tick%6==0:
		for m in runners.men.values():
			if m.status=="on" and m.away and not m.forced and m.to>0:
				var advantage := throws.eta(m.to,now,false)-Bases.eta(m,now)
				runners.consider(m,advantage,result.caught)
