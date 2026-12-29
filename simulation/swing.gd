## B2/B3. SI input, explicit cm/ms and degree boundaries at the tuning formulas.
extends RefCounted

enum { TAKE, NORMAL, POWER, BUNT }
const LEAD := [0.0,.145,.175,.09]
const WINDOW := [0.0,76.0,56.0,0.0]
const RADII := [Vector2.ZERO,Vector2(16,9),Vector2(12,7),Vector2(18,8)]
var mode := TAKE
var aim: Vector3
var pressed: float
var delta_ms := 0.0
var diff := Vector2.ZERO
var hit := false
var quality := 0.0
var exit_speed := 0.0
var spray := 0.0
var elevation := 0.0
var rpm := 0.0
var in_time := false
var on_target := false

static func radii(action: int, skill := 50.0, assisted := false) -> Vector2:
	return RADII[action] * (1+.004*(skill-50)) * (1.2 if assisted and action==NORMAL else 1.0)

func evaluate(action: int, timestamp: float, cursor: Vector3, t0: float, ball: Vector3,
		speed: float, left := false, skill := 50.0, strength := 50.0, eye := 50.0, assisted := false, effects := {}) -> void:
	mode = action
	aim = cursor
	pressed = timestamp
	delta_ms = (timestamp + LEAD[action] - t0)*1000.0
	diff = Vector2(ball.x-cursor.x,ball.y-cursor.y)*100.0
	var offset := diff/(radii(action,skill,assisted)*float(effects.get("axes",1.0)))
	var r2 := offset.length_squared()
	on_target = r2 <= 1.000001
	var limit: float = (WINDOW[action] + .28*(eye-50))*(1.15 if assisted and action==NORMAL else 1.0)
	limit = minf(100,limit+effects.get("timing",0.0))
	in_time = delta_ms <= .000001 if mode == BUNT else absf(delta_ms) <= limit+.000001
	hit = on_target and in_time
	if not hit:
		return
	if mode == BUNT:
		exit_speed = 4+5*r2
		elevation = 3+28*offset.y
		spray = aim.x/.50*38+15*offset.x
		return
	var u := clampf(delta_ms/limit,-1,1)
	quality = clampf(1-.55*r2-.45*u*u,0,1)
	exit_speed = clampf(12+22*quality+.10*(strength-50)+.12*(speed-35)+((8+effects.get("drive",0.0))*quality if mode==POWER else 0.0),8,48)
	spray = (-58 if left else 58)*u + 9*offset.x
	elevation = 12+52*offset.y
	rpm = clampf(900+1900*offset.y,-800,2600)

func barrel() -> bool:
	return hit and mode != BUNT and quality >= .90
