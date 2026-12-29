## C2. Distance to the shared rectangle includes the rounded corners of a grazing ball.
extends RefCounted
const F = preload("res://field/dimensions.gd")

static func contains(center: Vector3, bounced := false) -> bool:
	var separation := Vector2(maxf(absf(center.x)-F.WIDTH*.5,0),
			center.y-clampf(center.y,F.LOW,F.HIGH))
	return not bounced and separation.length_squared() <= F.RADIUS*F.RADIUS + 1e-8
