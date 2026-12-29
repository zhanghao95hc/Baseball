## A compact, read-only version of the P5 replay for the school album.
## Store observations only. Never decode objects, scripts or input streams.
extends RefCounted
const Tape = preload("res://simulation/highlight.gd")
const Duel = preload("res://simulation/duel.gd")
const CLIP_FIELDS := ["frames","board","events","row","pitcher","batting","batter","start","end","action_time",
	"finish_time","field_start","caught_at","highlight","stealing","attempt","positions","pending","windup","id"]
const PITCH_FIELDS := ["kind","samples","contact_time","plate_time","glove_time","contact","actual","launch"]
const SWING_FIELDS := ["mode","aim","pressed","delta_ms","hit","rpm","elevation","spray","exit_speed","quality"]
const FLIGHT_FIELDS := ["samples","landing","flight_time","wall_time","wall_height","over_wall","pole","off_line","peak"]
const LIMIT := 32 * 1024 * 1024

static func _extract(source: RefCounted, fields: Array) -> Dictionary:
	var out := {}
	for field in fields: out[field] = source.get(field)
	return out

static func pack(tape: Tape) -> Dictionary:
	var content := {"clip":_extract(tape,CLIP_FIELDS),"pitch":_extract(tape.pitch,PITCH_FIELDS),
		"swing":_extract(tape.swing,SWING_FIELDS),"path":_extract(tape.path,FLIGHT_FIELDS) if tape.path else {}}
	var bytes := var_to_bytes(content)
	if bytes.size()>LIMIT: return {}
	return {"version":1,"length":bytes.size(),"data":bytes.compress(FileAccess.COMPRESSION_ZSTD)}

static func _fill(target: RefCounted, fields: Array, source: Dictionary) -> bool:
	if not source.has_all(fields): return false
	for field in fields:
		if typeof(target.get(field))!=typeof(source[field]): return false
		target.set(field,source[field])
	return true

static func restore(record: Dictionary) -> Tape:
	if record.get("version")!=1 or not record.get("data") is PackedByteArray: return null
	var count := int(record.get("length",0))
	if count<=0 or count>LIMIT: return null
	var raw: PackedByteArray = record.data.decompress(count,FileAccess.COMPRESSION_ZSTD)
	if raw.size()!=count: return null
	var data = bytes_to_var(raw)
	if not data is Dictionary: return null
	for key in ["clip","pitch","swing","path"]:
		if not data.get(key) is Dictionary: return null
	var tape := Tape.new()
	if not _fill(tape,CLIP_FIELDS,data.clip): return null
	tape.pitch = Duel.Pitch.new()
	tape.swing = Duel.Swing.new()
	if not _fill(tape.pitch,PITCH_FIELDS,data.pitch) or not _fill(tape.swing,SWING_FIELDS,data.swing): return null
	if not data.path.is_empty():
		tape.path = Duel.Flight.new()
		if not _fill(tape.path,FLIGHT_FIELDS,data.path): return null
	if not tape.frames.size() or not tape.pitch.samples.size() or not tape.positions.has("C"): return null
	return tape
