## B4/B5. The completed plan owns its sampled trajectory. Retries reuse this object.
extends "res://simulation/fastball.gd"

const NAMES := ["四缝线", "滑球", "变速球"]
const LABELS := ["四缝线", "滑球", "变速球", "曲球", "指叉球"]
const RATIOS := [1.0, .89, .80, .76, .87]
const MOVEMENT := [BREAK, Vector3(.28,-.04,0), Vector3(-.16,.05,0), Vector3(.12,-.32,0), Vector3(-.05,-.16,0)]
const COST := [2.0, 2.4, 1.8, 2.3, 2.8]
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

static func radius(p: float, e: float, stamina := 1.0, control := 50.0) -> float:
	return (4.0 + .10*(100-control) + 6*p*p + 30*absf(e) + 20*maxf(0,.30-stamina))*.01

static func speed_for(slot: int, p: float, stamina := 1.0, vmax := 140.0) -> float:
	return vmax/3.6 * RATIOS[slot] * (.90+.10*p) * (1-.20*maxf(0,.30-stamina))

static func cost(slot: int, p: float) -> float:
	return COST[slot]*(.75+.50*p)

func fixed(start: Vector3, slot: int) -> void:
	kind = slot
	planned = FIXED[slot]
	power = 1
	error = 0
	dispersion = 0
	roll_seed = 0
	offset = Vector3.ZERO
	custom = false
	_fit(start,1.0)

func execute(start: Vector3, slot: int, location: Vector3, strength: float, reading: float,
		draw_seed: int, stamina := 1.0, control := 50.0, spin := 50.0, left := false, vmax := 140.0) -> void:
	kind = slot
	custom = true
	planned = location
	power = clampf(strength,0,1)
	error = clampf(reading,0,1)-MARK
	dispersion = radius(power,error,stamina,control)
	roll_seed = draw_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = roll_seed
	offset = Vector3.RIGHT.rotated(Vector3.BACK,TAU*rng.randf()) * (sqrt(rng.randf())*dispersion)
	_fit(start,stamina,spin,left,vmax)

func _fit(start: Vector3, stamina: float, spin := 50.0, left := false, vmax := 140.0) -> void:
	var movement: Vector3 = MOVEMENT[kind] * (1+.005*(spin-50))
	if left:
		movement.x *= -1
	build(start,planned+offset,speed_for(kind,power,stamina,vmax),movement)
	actual = position_at(plate_time)
	contact = position_at(contact_time)
	var i := floori(contact_time * HZ)
	incoming = samples[i].distance_to(samples[i+1]) * HZ
