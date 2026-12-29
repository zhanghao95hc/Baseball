## C2/C3. A batted ball is undecided until its first decisive event.
extends RefCounted
const F = preload("res://field/dimensions.gd")
const Zone = preload("res://rules/zone.gd")
var grounded := false
var wall_hit := false
var caught := false
var fair := false
var first_touch := -1.0
var first_side := true
var possible_popup := false
var popup := false
var decision := ""
var touched_at := -1.0

static func pitch_call(center: Vector3, swung: bool, bounced := false) -> String:
	if swung:
		return "swing_miss"
	return "called_strike" if Zone.contains(center,bounced) else "ball"

static func inside(pos: Vector3) -> bool:
	return -pos.z>=absf(pos.x)-.000001

static func past_bases(pos: Vector3) -> bool:
	return absf(pos.x)-pos.z >= F.CORNER*2.0-.000001

func contact(before: Dictionary, bunt: bool, info: Dictionary) -> void:
	possible_popup = (before.outs<2 and before.bases[0]!=0 and before.bases[1]!=0
		and not bunt and not info.get("line_drive",false)
		and info.get("angle",0)>=30 and info.get("infielder_margin",0)>=.35)

func _decide(in_play: bool) -> void:
	if fair or decision!="":
		return
	if not in_play:
		possible_popup = false
		decision = "foul"
	else:
		fair = true
		popup = possible_popup

func observe(e: Dictionary) -> void:
	var p: Vector3 = e.pos
	match e.type:
		"ground":
			grounded = true
			if first_touch>=0:
				_decide(first_side)
			elif past_bases(p):
				_decide(inside(p))
		"pass":
			if grounded:
				_decide(inside(p))
		"bag":
			_decide(true)
		"stop":
			_decide(inside(p))
		"control","deflect":
			if first_touch<0:
				first_touch = e.time
				first_side = inside(p)
			if grounded or wall_hit:
				_decide(first_side)
			elif e.type=="control":
				# A legal catch takes precedence even on the foul side.
				caught = true
				fair = first_side
				popup = fair and possible_popup
				touched_at = first_touch
			elif first_side:
				_decide(true)
		"wall","pole":
			var cleared := p.y>F.WALL if e.type=="pole" else p.y-F.RADIUS>F.WALL
			_decide(e.type=="pole" or inside(p))
			if fair and cleared:
				decision = "ground_double" if grounded else "home_run"
			wall_hit = true
