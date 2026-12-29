## D1/H5. Fixed, semi-implicit integration. Renderers only read the sampled path.
extends RefCounted
const F = preload("res://field/dimensions.gd")
const Path = preload("res://simulation/fastball.gd")
const DT := Path.DT

var samples := PackedVector3Array()
var landing := Vector3.ZERO
var flight_time := -1.0
var wall_height := -1.0
var wall_time := -1.0
var over_wall := false
var pole := false
var off_line := false
var peak := 0.0

static func distance(p: Vector3) -> float:
	return Vector2(p.x,p.z).length()

static func _gap(p: Vector3) -> float:
	return F.wall_radius(atan2(p.x,-p.z)) - distance(p)

func position_at(t: float) -> Vector3:
	return Path.at(samples,t)

func launch(start: Vector3, speed: float, degrees: float, spin: float, bearing := 0.0,
		collisions := true) -> void:
	samples = PackedVector3Array([start])
	var angle := deg_to_rad(bearing)
	var loft := deg_to_rad(degrees)
	var forward := Vector3(sin(angle),0,-cos(angle))
	var v := speed * (forward*cos(loft)+Vector3.UP*sin(loft))
	var p := start
	var rolling := false
	off_line = absf(bearing) > 45
	flight_time = -1
	wall_time = -1
	wall_height = -1
	over_wall = false
	pole = false
	peak = p.y
	for step in 1800:
		var prev := p
		if rolling:
			v = v.move_toward(Vector3.ZERO,(3.0 if F.soil(p) else 4.2)*DT)
			p += v*DT
			p.y = F.RADIUS + F.elevation(p)
		else:
			var lift_dir := Vector3.UP.slide(v.normalized()).normalized()
			v += (Path.GRAVITY - Path.DRAG*v.length()*v + lift_dir*(.0000011*spin*v.length_squared())) * DT
			p += v*DT
			peak = maxf(peak,p.y)
		# The pole is a 12 cm radius cylinder at the painted line.
		if collisions and wall_time<0 and absf(bearing)>43 and absf(p.x)>68 and absf(p.x)<71:
			var upright := F.edge(signf(p.x)*PI/4)
			var a := Vector2(prev.x,prev.z)
			var step_xz := Vector2(p.x,p.z)-a
			var delta := Vector2(upright.x,upright.z)-a
			var u := clampf(delta.dot(step_xz)/maxf(.0000001,step_xz.length_squared()),0.,1.)
			if (delta-u*step_xz).length()<=.12+F.RADIUS and lerpf(prev.y,p.y,u)>F.WALL and lerpf(prev.y,p.y,u)<=14.:
				pole = true
				off_line = false
				wall_time = (step+u)*DT
				wall_height = lerpf(prev.y,p.y,u)
				over_wall = flight_time<0.
				samples.append(p)
				break
		# Intersect the angular fence within the tick. Only a first-flight clearance counts.
		if wall_time < 0 and not off_line and _gap(p) <= 0:
			var part := _gap(prev)/(_gap(prev)-_gap(p))
			var point := prev.lerp(p,part)
			wall_height = point.y
			wall_time = (step+part)*DT
			if collisions:
				over_wall = flight_time < 0 and point.y - F.RADIUS > F.WALL
				if not over_wall:
					var a := atan2(point.x,-point.z)
					var tangent := (F.edge(a+.001)-F.edge(a-.001)).normalized()
					var normal := tangent.cross(Vector3.UP)
					v -= 1.45*v.project(normal)
					p = point + v*((1-part)*DT)
		var floor_y := F.RADIUS+F.elevation(p) if collisions else 0.0
		if not rolling and p.y <= floor_y and v.y <= 0:
			var last_height := prev.y-(F.RADIUS+F.elevation(prev) if collisions else 0.0)
			var part := clampf(last_height/maxf(.000001,last_height+floor_y-p.y),0,1)
			var point := prev.lerp(p,part)
			point.y = floor_y
			if flight_time < 0:
				landing = point
				flight_time = (step+part)*DT
			if not collisions or over_wall or off_line:
				samples.append(point)
				break
			v *= Vector3(.78,-.38,.78)
			if v.y < 1.0:
				rolling = true
				v.y = 0
			p = point + v*((1-part)*DT)
		samples.append(p)
		if rolling and v.is_zero_approx():
			break
