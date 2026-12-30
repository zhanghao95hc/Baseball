## H2. One independent checkpoint contains both the run and the record
## book. No separate payout or global flag can be applied a second time.
extends RefCounted
const Run = preload("res://expedition/run.gd")
const VERSION := 1
const CONTENT := "P6d-1"
var path := "user://qingxi-expedition.json"
var warning := ""
var protected := false

func _init(location := "") -> void:
	if location!="": path = location

func _history_ok(archive: Array) -> bool:
	for entry in archive:
		if not entry is Dictionary or entry.get("captain") not in Run.CAPTAINS or entry.get("wins") not in range(6): return false
		if not entry.get("seed") is int or not entry.get("results") is Array or entry.results.size()!=mini(entry.wins+1,5): return false
		for i in entry.results.size():
			var g = entry.results[i]
			if not g is Dictionary or g.get("rival") not in range(22) or g.get("won")!=(i<entry.wins): return false
			if not g.get("innings") is int or g.innings<3 or not g.get("score") is Array or g.score.size()!=2: return false
			if not g.score.all(func(v): return v is int and v>=0) or g.score[0]==g.score[1] or g.won!=(g.score[1]>g.score[0]): return false
			if not g.get("counts") is Array or g.counts.size()!=7 or not g.counts.all(func(n): return n is int and n>=0): return false
	return true

# Rebuild only the small team and its transactions, never replay pitches.
# Candidates, stats and energy have to agree before accepting a checkpoint.
func valid(snapshot: Dictionary, archive: Array) -> bool:
	if not snapshot.has_all(["seed","captain","turn","mode","focus_id","pick","order","roles","phase","serial","games","claims"]): return false
	if not snapshot.seed is int or snapshot.seed<=0 or snapshot.captain not in Run.CAPTAINS: return false
	if snapshot.mode not in range(3) or snapshot.turn not in range(1,6) or not snapshot.serial is int: return false
	for field in ["games","claims","order","roles"]:
		if not snapshot[field] is Array: return false
	if snapshot.games.size()>5 or snapshot.claims.size()>4 or not _history_ok(archive): return false
	var team := Run.new()
	var finished: bool = snapshot.phase=="finished"
	if finished and archive.is_empty(): return false
	team.assemble(snapshot.seed,snapshot.captain,archive.slice(0,-1) if finished else archive)
	for i in snapshot.games.size():
		var game = snapshot.games[i]
		if not game is Dictionary or not game.get("order") is Array or not game.get("roles") is Array: return false
		if not team.lock_line(game.order,game.roles): return false
		team.d.pick = team.choices().find(game.get("rival"))
		if team.d.pick<0 or not team.settle(game): return false
		if i<snapshot.claims.size():
			var entry = snapshot.claims[i]
			if not entry is Dictionary or not entry.get("key") is String or not entry.get("target") is int: return false
			if not team.claim(i+1,entry.key,entry.target): return false
	if snapshot.phase=="ready":
		if not team.lock_line(snapshot.order,snapshot.roles) or snapshot.pick not in range(team.choices().size()): return false
		team.d.pick = snapshot.pick
	if snapshot.focus_id not in team.d.members or snapshot.serial<1: return false
	team.d.focus_id = snapshot.focus_id
	team.d.mode = snapshot.mode
	team.d.serial = snapshot.serial
	return team.d==snapshot and team.history==archive

func _read(file: String) -> Run:
	if not FileAccess.file_exists(file): return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file))!=OK: return null
	var header = json.data
	if not header is Dictionary or header.get("mode")!="qingxi-expedition": return null
	if header.get("version")!=VERSION or header.get("content")!=CONTENT:
		protected = true
		warning = "征程档案版本不兼容，已保护原件。"
		return null
	var raw = header.get("payload")
	if not raw is String or raw.sha256_text()!=header.get("check"): return null
	var record = Marshalls.base64_to_variant(raw,false)
	if not record is Dictionary or not record.get("state") is Dictionary or not record.get("history") is Array: return null
	if record.state.get("serial")!=header.get("last") or not valid(record.state,record.history): return null
	var team := Run.new()
	team.d = record.state
	team.history = record.history
	return team

func restore() -> Run:
	warning = ""
	protected = false
	var run := _read(path)
	if run or protected: return run
	run = _read(path+".bak")
	if run: warning = "已从上一次征程备份恢复。"
	elif not protected and (FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak")):
		protected = true
		warning = "征程档案无法读取，原件已保留。"
	return run

func store(run: Run) -> bool:
	if protected or not run: return false
	var raw := Marshalls.variant_to_base64({"state":run.d,"history":run.history},false)
	var f := FileAccess.open(path+".new",FileAccess.WRITE)
	if not f: return false
	f.store_string(JSON.stringify({"version":VERSION,"content":CONTENT,"mode":"qingxi-expedition","last":run.d.serial,
		"saved":Time.get_datetime_string_from_system(true),"payload":raw,"check":raw.sha256_text()}))
	f.close()
	if not _read(path+".new"): return false
	var dir := DirAccess.open(path.get_base_dir())
	var prior := _read(path)
	if protected: return false
	if prior:
		if dir.copy(path,path+".bak")!=OK: return false
	elif FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak"):
		if not _read(path+".bak"): return false
	return dir.rename(path+".new",path)==OK
