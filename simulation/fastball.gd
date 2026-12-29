## Shared P0/P1 trajectory. Spin and velocity are fixed before release.
extends RefCounted
const Field = preload("res://field/dimensions.gd")
const HZ := 120
const DT := 1.0 / HZ
const SPEED := 140.0 / 3.6
const CATCH_Z := 0.52
const BREAK := Vector3(-0.04, 0.32, 0)
const GRAVITY := Vector3(0, -9.81, 0)
const DRAG := 0.0048

var samples := PackedVector3Array()
var lift := Vector3.ZERO
var launch := Vector3.ZERO
var contact_time: float
var plate_time: float
var glove_time: float
var actual_break: Vector3

func _trace(start: Vector3, initial: Vector3, spin: Vector3) -> PackedVector3Array:
	var points := PackedVector3Array([start])
	var p := start
	var v := initial
	for i in 120:
		var speed := v.length()
		var spin_accel := spin.slide(v/speed) * speed * speed
		v += (GRAVITY - DRAG * speed * v + spin_accel) * DT
		p += v * DT
		points.append(p)
		if p.z >= CATCH_Z:
			break
	return points

static func crossing(points: PackedVector3Array, z: float) -> float:
	for i in range(1, points.size()):
		if points[i].z >= z:
			return (i - 1 + inverse_lerp(points[i-1].z, points[i].z, z)) * DT
	return -1.0

static func at(points: PackedVector3Array, seconds: float) -> Vector3:
	var tick := clampf(seconds * HZ, 0, points.size() - 1)
	var index := int(tick)
	return points[index].lerp(points[mini(index+1, points.size()-1)], tick - index)

func build(start: Vector3, target := Field.TARGET, speed := SPEED, movement := BREAK) -> void:
	var dist := Field.FRONT - start.z
	var flight := dist / speed
	launch = (target - start - GRAVITY * flight * flight * 0.5 - movement).normalized() * speed
	lift = movement * (2.0 / (dist * dist))
	# Fit a fixed initial velocity and lift before release. No in-flight retargeting.
	for iteration in 6:
		samples = _trace(start, launch, lift)
		plate_time = crossing(samples, Field.FRONT)
		var plate := at(samples, plate_time)
		var zero_spin := _trace(start, launch, Vector3.ZERO)
		actual_break = plate - at(zero_spin, crossing(zero_spin, Field.FRONT))
		if iteration < 5:
			lift += (movement - actual_break) * (2.0 / (dist * dist))
			launch = (launch + (target - plate) / plate_time).normalized() * speed
	contact_time = crossing(samples, Field.CONTACT)
	glove_time = crossing(samples, CATCH_Z)

func position_at(seconds: float) -> Vector3:
	return at(samples, minf(seconds, glove_time))
