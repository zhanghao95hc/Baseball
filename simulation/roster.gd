## E1/E2. Ratings belong to the lineup, never to the active camera.
extends RefCounted
const BATS := [
	[68,48,66,77,0],[64,54,63,72,1],[72,74,51,55,0],[57,91,52,39,1],
	[56,82,42,52,0],[44,65,53,46,1],[53,58,62,40,0],[61,36,56,66,1],[51,49,49,59,0],
	[66,38,64,93,1],[71,35,70,70,0],[75,60,82,46,0],[49,96,48,44,0],
	[63,70,54,62,1],[59,64,47,52,0],[60,41,59,72,1],[48,62,50,57,0],[42,34,56,49,0]]
const GLOVES := {"C":[72,78],"SS":[76,62],"2B":[76,62],"LF":[65,74],"CF":[65,74],"RF":[65,74]}
const ACCEL := .55

static func assign(state) -> void:
	for side in 2:
		for slot in 9:
			var uid: int = state.order[side][slot]
			var row: Dictionary = state.players[uid]
			var bat: Array = BATS[side*9+slot]
			var field: Array = GLOVES.get(row.position,[55,58])
			var pitcher := [55,78,34,151] if side==0 else [80,72,68,140]
			if row.position!="P":
				pitcher = [30,30,50,0]
			row.merge({"contact":bat[0],"power":bat[1],"eye":bat[2],"speed":bat[3],"left":bool(bat[4]),
				"field":field[0],"arm":field[1],"control":pitcher[0],"spin":pitcher[1],
				"endurance":pitcher[2],"vmax":pitcher[3]},true)

static func speed(row: Dictionary) -> float:
	return 6+.032*row.speed

static func reaction(row: Dictionary) -> float:
	return .38-.0025*row.field

static func turn(row: Dictionary) -> float:
	return .46-.002*row.field

static func arm(row: Dictionary) -> float:
	return 22+.16*row.arm

static func travel(distance: float, vmax: float, initial := 0.0) -> float:
	var d := maxf(distance,0)
	var accel := vmax/ACCEL
	var fast := (vmax*vmax-initial*initial)/(2*accel)
	if d<fast:
		return (sqrt(initial*initial+2*accel*d)-initial)/accel
	return (vmax-initial)/accel + (d-fast)/vmax
