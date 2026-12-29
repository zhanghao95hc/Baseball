## H1. One timeline in simulated seconds since release. Keep sub-tick order.
extends RefCounted
const HZ := 120
const TYPES := ["swing","focus","plate","contact","ground","pass","bag","stop","deflect","control",
	"wall","pole","throw","step","tag","leave","arrive","motion","check"]

static func at(t: float, type: String, actor := 0, target := 0, pos := Vector3.ZERO, details := {}) -> Dictionary:
	return {"time":t,"type":type,"actor":actor,"target":target,"pos":pos,"data":details}

static func normalize(input: Array) -> Array:
	var events := []
	for raw in input:
		if not raw is Dictionary or raw.get("type") not in TYPES:
			return []
		if typeof(raw.get("time")) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(raw.time) or raw.time<0:
			return []
		if not raw.get("pos") is Vector3 or not raw.pos.is_finite() or not raw.get("data") is Dictionary:
			return []
		if typeof(raw.get("actor"))!=TYPE_INT or typeof(raw.get("target"))!=TYPE_INT:
			return []
		var event: Dictionary = raw.duplicate(true)
		event.tick = floori(event.time*HZ)
		event.fraction = event.time*HZ-event.tick
		event.seq = events.size()
		events.append(event)
	events.sort_custom(_earlier)
	for i in events.size():
		events[i].seq = i+1
	return events

static func _earlier(a: Dictionary, b: Dictionary) -> bool:
	if a.time!=b.time:
		return a.time<b.time
	# Preserve physical observations, credit a tied arrival before the putout,
	# then check whether all action is over. No rounding to the display frame.
	var priority := {"arrive":1,"step":2,"tag":2,"check":3}
	var aw: int = priority.get(a.type,0)
	var bw: int = priority.get(b.type,0)
	return aw<bw if aw!=bw else a.seq<b.seq
