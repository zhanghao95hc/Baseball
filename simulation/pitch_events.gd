## Convert P1 physics into observations. Never assume a fair landing is a hit.
extends RefCounted
const Pitch = preload("res://simulation/pitch.gd")
const Swing = preload("res://simulation/swing.gd")
const Flight = preload("res://simulation/batted_ball.gd")
const F = preload("res://field/dimensions.gd")
const E = preload("res://rules/events.gd")
const Ball = preload("res://rules/ball.gd")
const ACTIONS := ["take","normal","power","bunt"]

static func info(p: Pitch, s: Swing) -> Dictionary:
	var commands := [{"type":"pitch","target":p.planned,"offset":p.offset,"launch":p.launch,"lift":p.lift}]
	if s.mode!=Swing.TAKE:
		commands.append({"type":ACTIONS[s.mode],"time":s.pressed,"aim":s.aim})
	return {"kind":p.kind,"speed":p.launch.length(),"location":p.actual,
		"cost":Pitch.cost(p.kind,p.power),"streams":{"scatter":p.roll_seed},"commands":commands}

static func observations(p: Pitch, s: Swing, flight: Flight) -> Array:
	if not s.hit:
		return [E.at(p.plate_time,"plate",0,0,p.actual,{"bounced":p.actual.y<=F.RADIUS})]
	var t := p.contact_time
	var events := [E.at(t,"contact",0,0,p.contact,{"angle":s.elevation})]
	if flight.wall_time>=0:
		var at_wall := flight.position_at(flight.wall_time)
		at_wall.y = flight.wall_height
		events.append(E.at(t+flight.wall_time,"pole" if flight.pole else "wall",0,0,at_wall))
	if flight.flight_time<0 or flight.over_wall:
		return events
	var land := flight.landing
	events.append(E.at(t+flight.flight_time,"ground",0,0,land))
	if Ball.past_bases(land):
		return events
	# Interpolate the crossing of the lines perpendicular to the foul lines at
	# first and third. Do not decide a slow roller from its initial direction.
	var prev := land
	var from_time := flight.flight_time
	for i in range(floori(from_time/Flight.DT)+1,flight.samples.size()):
		var now := flight.samples[i]
		if Ball.past_bases(now):
			var start := absf(prev.x)-prev.z
			var end := absf(now.x)-now.z
			var part := clampf((F.CORNER*2-start)/maxf(.0000001,end-start),0,1)
			var cross := prev.lerp(now,part)
			var sec := lerpf(from_time,i*Flight.DT,part)
			var bag := F.FIRST if cross.x>0 else F.THIRD
			var hit_bag := Vector2(cross.x-bag.x,cross.z-bag.z).length()<=.225+F.RADIUS and cross.y<=.11+F.RADIUS
			events.append(E.at(t+sec,"bag" if hit_bag else "pass",0,1 if cross.x>0 else 3,cross))
			return events
		prev = now
		from_time = i*Flight.DT
	events.append(E.at(t+maxf(from_time,flight.flight_time),"stop",0,0,prev))
	return events
