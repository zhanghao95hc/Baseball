## H2. Separate local challenge milestones and two home run boards.
extends RefCounted
var path := "user://showcase-results.json"
var progress := {}
var boards := [[],[]]
var warning := ""
var protected := false
var serial := 0

func _init(file := "") -> void:
	if file!="": path = file
	var data := _read(path)
	if data.is_empty() and not protected and FileAccess.file_exists(path+".bak"):
		data = _read(path+".bak")
		if data.size(): warning = "已从备份恢复挑战与排行榜"
	if not data.is_empty():
		progress = data.progress
		boards = data.boards
		serial = int(data.last)

func _read(file: String) -> Dictionary:
	if not FileAccess.file_exists(file): return {}
	var decoder := JSON.new()
	if decoder.parse(FileAccess.get_file_as_string(file))!=OK: return {}
	var obj = decoder.data
	if not obj is Dictionary: return {}
	if int(obj.get("version",0))>1:
		protected = true
		warning = "成绩来自新版，保留原文件"
		return {}
	if obj.get("mode")!="showcase" or obj.get("version")!=1: return {}
	var payload := str(obj.get("payload",""))
	if payload.sha256_text()!=obj.get("check"): return {}
	if decoder.parse(payload)!=OK: return {}
	var data = decoder.data
	if not data is Dictionary or not data.get("progress") is Dictionary or not data.get("boards") is Array or data.boards.size()!=2 or not data.has("last"): return {}
	for entries in data.boards:
		if not entries is Array: return {}
		for row in entries:
			if not row is Dictionary or not row.has_all(["homers","best","total"]): return {}
	for record in data.progress.values():
		if not record is Dictionary or not record.has_all(["first","fewest","branches"]): return {}
	return data

func store() -> bool:
	if protected: return false
	var raw := JSON.stringify({"progress":progress,"boards":boards,"last":serial+1,"saved":Time.get_datetime_string_from_system(true)})
	var file := FileAccess.open(path+".new",FileAccess.WRITE)
	if not file: return false
	file.store_string(JSON.stringify({"version":1,"mode":"showcase","content":"1.0","check":raw.sha256_text(),"payload":raw}))
	file.close()
	if _read(path+".new").is_empty(): return false
	var dir := DirAccess.open(path.get_base_dir())
	if not _read(path).is_empty() and dir.copy(path,path+".bak")!=OK: return false
	if protected or dir.rename(path+".new",path)!=OK: return false
	serial += 1
	return true

func cleared(index: int) -> bool:
	return progress.get(str(index),{}).get("first","")!=""

func record_challenge(result: Dictionary, branches: Array) -> bool:
	var key := str(result.index)
	var row: Dictionary = progress.get(key,{"first":"","fewest":0,"branches":[]})
	for branch in branches:
		if branch not in row.branches: row.branches.append(branch)
	if result["pass"]:
		if row.first=="":
			row.first = Time.get_datetime_string_from_system()
			row.fewest = result.pitches
		if result.pitches<=row.fewest:
			row.options = result.get("options",{}).duplicate()
			row.fewest = result.pitches
	progress[key] = row
	return store()

static func beats(a: Dictionary,b: Dictionary) -> bool:
	for key in ["homers","best","total"]:
		if a[key]!=b[key]: return a[key]>b[key]
	return false

func rank(row: Dictionary, board: int) -> int:
	var index := 1
	for prev in boards[board]:
		if beats(prev,row): index+=1
	return index

func record_derby(row: Dictionary, board: int) -> bool:
	var rows: Array = boards[board]
	rows.append(row.duplicate())
	rows.sort_custom(beats)
	if rows.size()>50: rows.resize(50)
	return store()
