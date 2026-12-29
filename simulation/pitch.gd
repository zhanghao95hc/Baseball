## B4/B5. The completed plan owns its sampled trajectory. Retries reuse this object.
extends "res://simulation/fastball.gd"

const NAMES := ["四缝线", "滑球", "变速球"]
const LABELS := ["四缝线", "滑球", "变速球", "曲球", "指叉球","二缝线","蝴蝶球"]
const RATIOS := [1.0, .89, .80, .76, .87, .96, .65]
const MOVEMENT := [BREAK, Vector3(.28,-.04,0), Vector3(-.16,.05,0), Vector3(.12,-.32,0), Vector3(-.05,-.16,0), Vector3(-.22,.16,0), Vector3.ZERO]
const COST := [2.0, 2.4, 1.8, 2.3, 2.8, 2.1, 1.6]
const FIXED := [Field.TARGET, Vector3(.16,.625,Field.FRONT), Vector3(-.115,.56,Field.FRONT)]
const MARK := .35
const CHARGE := .8
const RETURN := .6
var kind := 0
var planned: Vector3
var actual: Vector3
var power := 1.0
var error := 0.0
var dispersion := 0.0
var offset := Vector3.ZERO
var roll_seed := 0
var contact: Vector3
var incoming: float
var custom := false
var effort := 1.0
var flutter := Vector4.ZERO

static func radius(p: float, e: float, stamina := 1.0, control := 50.0) -> float:
	return (4.0 + .10*(100-control) + 6*p*p + 30*absf(e) + 20*maxf(0,.30-stamina))*.01

static func speed_for(slot: int, p: float, stamina := 1.0, vmax := 140.0) -> float:
	return vmax/3.6 * RATIOS[slot] * (.90+.10*p) * (1-.20*maxf(0,.30-stamina))

static func cost(slot: int, p: float) -> float:
	return COST[slot]*(.75+.50*p)

func fixed(start: Vector3, slot: int) -> void:
	kind = slot
	planned = FIXED[slot] if slot<FIXED.size() else Field.TARGET
	power = 1
	error = 0
	dispersion = 0
	roll_seed = 0
	offset = Vector3.ZERO
	custom = false
	_fit(start,1.0)

func execute(start: Vector3, slot: int, location: Vector3, strength: float, reading: float,
		draw_seed: int, stamina := 1.0, control := 50.0, spin := 50.0, left := false, vmax := 140.0, effects := {}) -> void:
	kind = slot
	custom = true
	planned = location
	power = clampf(strength,0,1)
	error = clampf(reading,0,1)-MARK
	dispersion = maxf(.02,radius(power,error,stamina,control)*effects.get("radius",1.0))
	effort = effects.get("effort",1.0)
	roll_seed = draw_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = roll_seed
	offset = Vector3.RIGHT.rotated(Vector3.BACK,TAU*rng.randf()) * (sqrt(rng.randf())*dispersion)
	_fit(start,1.0 if effects.get("fresh",false) else stamina,spin,left,vmax+effects.get("speed",0.0))

func _fit(start: Vector3, stamina: float, spin := 50.0, left := false, vmax := 140.0) -> void:
	var movement: Vector3 = MOVEMENT[kind] * (1+.005*(spin-50))
	if left:
		movement.x *= -1
	build(start,planned+offset,speed_for(kind,power,stamina,vmax),movement)
	if kind==6:
		_knuckle(start)
	actual = position_at(plate_time)
	contact = position_at(contact_time)
	var i := floori(contact_time * HZ)
	incoming = samples[i].distance_to(samples[i+1]) * HZ

# B5. Fit the mean trajectory first. The seam force is drawn only once at
# release. Bound its time integral, never steer the ball after the draw.
func _knuckle(start: Vector3) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = roll_seed+64591
	flutter = Vector4(random.randf_range(0,TAU),random.randf_range(0,TAU),
		random.randf_range(2.1,6.0),random.randf_range(2.1,6.0))
	var mean := at(samples,plate_time)
	var acc := .332 / pow(plate_time+DT,2)
	var point := start
	var v := launch
	samples = PackedVector3Array([point])
	for step in 150:
		var t := step*DT
		var force := Vector3(sin(flutter.x+flutter.z*t),sin(flutter.y+flutter.w*t),0)*acc
		v += (GRAVITY-DRAG*v.length()*v+force)*DT
		point += v*DT
		samples.append(point)
		if point.z>=CATCH_Z:
			break
	contact_time = crossing(samples,Field.CONTACT)
	plate_time = crossing(samples,Field.FRONT)
	glove_time = crossing(samples,CATCH_Z)
	actual_break = at(samples,plate_time)-mean
