## Single-year checkpoint. Deliberately isolated from settings and short modes.
extends RefCounted
const Year = preload("res://career/year.gd")
const VERSION := 1
var path := "user://qingxi-year.json"
var warning := ""
var protected := false

func _init(location := "") -> void:
	if location!="": path = location

func valid(data: Dictionary) -> bool:
	if not data.has_all(["phase","turn","seed","members","registered","order","roles","players","training",
		"archives","games","serial","seniors","partners","pairs","shared","schedule","pool","seen","picked","rotation",
		"captain","focus_id","mode","goal","messages","yearbook","turn_gain","bonus","cabinet","next_id",
		"fixtures","review","national","regional","wins","defeat","hits","first_hit","training_gain","autumn",
		"scouted","school_history","reserve"]): return false
	if data.phase not in ["spring","autumn","plan","play","report","closed"] or data.turn not in range(1,25): return false
	if data.mode not in range(3) or data.goal not in range(3) or not data.players is Dictionary: return false
	for key in ["members","registered","order","roles","training","seniors","pool","seen","picked","rotation","archives","games"]:
		if not data[key] is Array: return false
	if data.members.size()>24 or data.registered.size()>16 or data.training.size()!=3 or data.order.size()!=9 or data.roles.size()!=9: return false
	for uid in data.members+data.pool+data.seniors+data.order:
		if not data.players.has(uid) or not data.players[uid] is Dictionary: return false
		var p: Dictionary = data.players[uid]
		if not p.has_all(["id","name","grade","number","main","sub","xp","cap","log","fatigue","pitches","left","throw_left","vmax"]): return false
		if p.id!=uid or p.main not in Year.POS or not p.sub is Array or p.sub.size()>2: return false
		if not p.xp is Dictionary or not p.cap is Dictionary: return false
		for stat in Year.STATS:
			if p.get(stat) not in range(1,100) or not p.xp.has(stat) or not p.cap.has(stat) or p.cap[stat]<p[stat]: return false
	for uid in data.members:
		if data.members.count(uid)!=1 or data.seniors.has(uid): return false
	for uid in data.registered:
		if not data.members.has(uid) or data.registered.count(uid)!=1: return false
	for slot in data.training:
		if not slot is Dictionary or slot.get("type") not in range(11) or not slot.get("ids") is Array or slot.ids.size()>6: return false
		for uid in slot.ids:
			if not data.members.has(uid) or slot.ids.count(uid)!=1: return false
	var y := Year.new()
	y.d = data
	if y.valid_line(data.order,data.roles,y.eligible())!="": return false
	for uid in data.members:
		if y.workload(uid)>2: return false
	if data.phase=="closed" and (data.turn!=24 or data.archives.size()!=data.seniors.size()): return false
	if data.phase=="play" and not y.scheduled(data.turn): return false
	if data.phase=="report" and (data.games.is_empty() or data.games.back().id!=y.season_id()): return false
	return true

func _read(file: String) -> Dictionary:
	if not FileAccess.file_exists(file): return {}
	var decoder := JSON.new()
	if decoder.parse(FileAccess.get_file_as_string(file))!=OK: return {}
	var blob = decoder.data
	if not blob is Dictionary or blob.get("mode")!="qingxi-year": return {}
	if int(blob.get("version",0))>VERSION:
		protected = true
		warning = "存档来自更新版本，请使用新版游戏。"
		return {}
	if blob.get("version")!=VERSION: return {}
	var raw := str(blob.get("payload",""))
	if raw.sha256_text()!=blob.get("check"): return {}
	# No object decoding. Preserve integer player IDs as dictionary keys.
	var data = Marshalls.base64_to_variant(raw,false)
	if not data is Dictionary or not valid(data) or data.serial!=blob.get("last"): return {}
	return data

func restore() -> Year:
	var data := _read(path)
	if data.is_empty() and not protected:
		data = _read(path+".bak")
		if not data.is_empty(): warning = "已从上一次校队备份恢复。"
		elif FileAccess.file_exists(path):
			protected = true
			warning = "校队档案校验未通过，已保留原文件。"
	if data.is_empty(): return null
	var y := Year.new()
	y.d = data
	return y

func store(y: Year) -> bool:
	if protected or not valid(y.d): return false
	var raw := Marshalls.variant_to_base64(y.d,false)
	var f := FileAccess.open(path+".new",FileAccess.WRITE)
	if not f: return false
	f.store_string(JSON.stringify({"mode":"qingxi-year","version":VERSION,"content":"P6a-1",
		"saved":Time.get_datetime_string_from_system(true),"last":y.d.serial,"payload":raw,"check":raw.sha256_text()}))
	f.close()
	if _read(path+".new").is_empty(): return false
	var dir := DirAccess.open(path.get_base_dir())
	if not _read(path).is_empty() and dir.copy(path,path+".bak")!=OK: return false
	return not protected and dir.rename(path+".new",path)==OK
