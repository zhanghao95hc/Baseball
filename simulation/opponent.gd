## D4. Receives public history, never a live pitch, MatchState or input provider.
extends RefCounted
const F = preload("res://field/dimensions.gd")
const GROUPS := ["fast","side","slow","drop","drop","fast","slow"]
const LATENCY := [.180,.135,.100]
const ERROR_MS := [42,29,19]
const REPEAT := [1.2,1.5,1.8]
var memory := []
var decisions := []
var level := 1
# Only a career rematch against the same exhausted pitcher opts in.
var conserve := false
var last_style := ""

static func lane(x: float, left: bool) -> int:
	var pos := -x if left else x
	return 0 if pos<-.072 else 2 if pos>.072 else 1

static func group(kind: int, x: float, left: bool) -> String:
	return GROUPS[kind]+str(lane(x,left))

func remember(kind: int, point: Vector3, left: bool, offered: bool, timing: float) -> void:
	var a := absf(point.x)-F.WIDTH*.5
	var b := maxf(F.LOW-point.y,point.y-F.HIGH)
	var region := ""
	if maxf(a,b)>F.RADIUS:
		region = ("inside" if lane(point.x,left)==0 else "outside") if a>b else ("low" if point.y<F.LOW else "high")
	memory.push_front({"kind":kind,"group":group(kind,point.x,left),"region":region,"swung":offered,"timing":timing,"left":left})
	if memory.size()>12:
		memory.pop_back()

func weights() -> Dictionary:
	var w := {}
	for code in ["fast","side","slow","drop"]:
		for i in 3:
			w[code+str(i)] = 1.0
	for i in memory.size():
		w[memory[i].group] += pow(.5,floori(i/4.0))
	if memory.size()>=2 and memory[0].group==memory[1].group:
		w[memory[0].group] *= REPEAT[level]
	return w

func anticipate() -> Dictionary:
	var w := weights()
	var best := "fast1"
	for key in w:
		if w[key]>w[best]:
			best = key
	var result := {"expected":best,"weight":w[best],"known":memory.size(),"latency":LATENCY[level]}
	decisions.append(result.duplicate())
	return result

# Reconstruct speed and curvature only from the delayed observations. Measurement
# errors are supplied by the observer, separately from the pitching RNG.
func read(prefix: PackedVector3Array, prior: Dictionary, left: bool, timing_noise: float) -> Dictionary:
	if prefix.size()<9:
		return {}
	var n := prefix.size()-1
	var span := n/120.0
	var velocity := (prefix[n]-prefix[0])/span
	if velocity.z<=0:
		return {}
	var expected: String = prior.expected
	var baseline := 39.0 if expected.begins_with("fast") else 31.0 if expected.begins_with("slow") else 34.0
	var bias := clampf((prior.weight-1)*.062,.025,.38)
	var dz := F.CONTACT-prefix[0].z
	var measured := (exp(.0048*dz)-1)*span/(exp(.0048*velocity.z*span)-1)
	var t0: float = lerpf(measured,dz/baseline,bias)+clampf(timing_noise,-2,2)*ERROR_MS[level]*.001
	# Fit a quadratic to the observed motion. Centered, equally spaced
	# samples make the constant, linear and quadratic terms orthogonal.
	var mean := Vector3.ZERO
	var slope := Vector3.ZERO
	var bend := Vector3.ZERO
	var variance := n*(n+2)/12.0
	var denominator := 0.0
	for i in prefix.size():
		var x := i-.5*n
		var square := x*x-variance
		mean += prefix[i]
		slope += prefix[i]*x
		bend += (prefix[i]-prefix[0])*square
		denominator += square*square
	var at := measured*120-.5*n
	var center := mean/prefix.size()+slope*(at/(variance*prefix.size()))
	center += bend*((at*at-variance)/denominator)*.96
	var lane_offset := (float(expected.right(1))-1)*.15*(-1 if left else 1)
	center.x = lerpf(center.x,lane_offset,bias)
	center.z = F.FRONT
	var chase := absf(center.x)<.283 and center.y>.42 and center.y<1.19
	var result := {"visible_samples":prefix.size(),"estimate":center,"t0":t0,
		"swings":chase,"reason":"estimated_strike" if chase else "hold","expected":expected}
	decisions.append(result.duplicate())
	return result

func intent(balls: int, strikes: int) -> Dictionary:
	var odds := Vector3(.4,.4,.2)
	if balls==3:
		odds = Vector3(.8,.2,0)
	elif strikes==2:
		odds = Vector3(.2,.35,.45)
	elif balls==0 and strikes==0:
		odds = Vector3(.6,.3,.1)
	var region := ""
	var counts := {}
	for item in memory.slice(0,8):
		if item.region!="":
			var key: String = item.region
			counts[key] = int(counts.get(key,0))+1 if item.swung else 0
			if counts[key]>=2 and region.is_empty():
				region = key
	if odds.z>0:
		var hold: bool = memory.size()>=2 and not memory[0].swung and not memory[1].swung
		var shift := -minf(.1,odds.z) if hold else .1 if region!="" else 0.0
		odds += Vector3(-shift,0,shift)
	return {"odds":odds,"chase_zone":region}

func plan(balls: int, strikes: int, slots: Array, left: bool, aggressive: bool, rng: RandomNumberGenerator) -> Dictionary:
	var choice := intent(balls,strikes)
	var p: Vector3 = choice.odds
	var roll := rng.randf()
	var style := "zone" if roll<p.x else "edge" if roll<p.x+p.y else "bait"
	var kind: int = slots[0] if rng.randf() < (.58 if aggressive else .38) else slots[rng.randi_range(1,slots.size()-1)] if slots.size()>1 else slots[0]
	var zone := ["inside","outside","low","high"][rng.randi_range(0,3)] as String
	if style=="bait" and choice.chase_zone!="":
		zone = choice.chase_zone
	var x := rng.randf_range(-.18,.18)
	var y := rng.randf_range(.54,1.06)
	var beyond := rng.randf_range(.08,.20) if style=="bait" else rng.randf_range(-.04,.04)
	if style!="zone":
		match zone:
			"low": y = F.LOW-beyond
			"high": y = F.HIGH+beyond
			_: x = (F.WIDTH*.5+beyond)*(-1 if (zone=="inside")!=left else 1)
	if memory.size()>=2 and group(kind,x,left)==memory[0].group and memory[0].group==memory[1].group and slots.size()>1:
		kind = slots[(slots.find(kind)+1)%slots.size()]
	last_style = style
	var power := rng.randf_range(.34,.62) if balls==3 else rng.randf_range(.64,1)
	if conserve and memory.size()<10:
		# Use the least costly fastball early. Keep the anti-repeat rule.
		if memory.size()%2==0 and not (memory.size()>=2 and memory[0].kind==0 and memory[1].kind==0):
			kind = slots[0]
		power = minf(power,.73)
	return {"kind":kind,"target":Vector3(x,y,F.FRONT),"power":power,
		"reading":clampf(.35+rng.randfn(0,.089),0,1),"style":style}
