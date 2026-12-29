## GDD D1 / C2 / G2. One unit = one metre. Home tip is the origin.
extends RefCounted

const BASE := 27.432
const CORNER := BASE / sqrt(2.0)
const FIRST := Vector3(CORNER, 0, -CORNER)
const SECOND := Vector3(0, 0, -2.0 * CORNER)
const THIRD := Vector3(-CORNER, 0, -CORNER)
const RUBBER := Vector3(0, 0.254, -18.4404)
const WIDTH := 0.4318
const FRONT := -WIDTH
const CONTACT := -0.55
const LOW := 0.50
const HIGH := 1.10
const TARGET := Vector3(0, (LOW + HIGH) * 0.5, FRONT)
const RADIUS := 0.0366
const WALL := 3.20
const MOUND_CENTER := Vector3(0, 0, RUBBER.z - 0.45)
const MOUND_RADIUS := 2.75

static func wall_radius(angle: float) -> float:
	return 98.0 + 22.0 * cos(2.0 * angle)

static func edge(angle: float) -> Vector3:
	return Vector3(sin(angle), 0, -cos(angle)) * wall_radius(angle)

static func soil(p: Vector3) -> bool:
	var ground := Vector2(p.x, p.z)
	if ground.distance_to(Vector2(0,-19)) > 28.5:
		return false
	if ground.length() < 4.15 or ground.distance_to(Vector2(0,MOUND_CENTER.z)) <= MOUND_RADIUS:
		return true
	for base in [FIRST, SECOND, THIRD]:
		if ground.distance_to(Vector2(base.x,base.z)) <= 3.4:
			return true
	return absf(p.x)/17.0 + absf(p.z+CORNER)/16.8 >= 1.0

static func elevation(p: Vector3) -> float:
	var dist := Vector2(p.x, p.z - MOUND_CENTER.z).length()
	return RUBBER.y * clampf((MOUND_RADIUS - dist) / (MOUND_RADIUS - 0.85), 0.0, 1.0)

static func zone() -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(-WIDTH/2, HIGH, FRONT), Vector3(WIDTH/2, HIGH, FRONT),
		Vector3(WIDTH/2, LOW, FRONT), Vector3(-WIDTH/2, LOW, FRONT)
	])
