## H2. One rolling checkpoint and three independent manual files.
extends RefCounted
const Year = preload("res://career/year.gd")
const VERSION := 3
const CONTENT := "P6c-1"
const EDITIONS := {1:"P6a-1",2:"P6b-1",3:CONTENT}
var read_version := VERSION
var migrated := false
var timestamp := ""
var path := "user://qingxi-year.json"
var warning := ""
var protected := false

func _init(location := "") -> void:
	if location!="": path = location

func manual(index: int):
	assert(index in range(1,4))
	return get_script().new(path.get_basename()+"-slot%d.json"%index)

func valid(data: Dictionary) -> bool:
	if not data.has_all(["phase","turn","seed","members","registered","order","roles","players","training",
		"archives","games","serial","seniors","partners","pairs","shared","schedule","pool","seen","picked","rotation",
		"captain","focus_id","mode","goal","messages","yearbook","turn_gain","bonus","cabinet","next_id",
		"fixtures","review","national","regional","wins","defeat","hits","first_hit","training_gain","autumn",
		"scouted","school_history","reserve","year","origin_seed","history","events","read_index","targets","photos",
		"first_run","last_walkoff","first_pair","first_gift","fills"]): return false
	for field in ["year","turn","seed","origin_seed","next_id","mode","goal","serial"]:
		if not data[field] is int: return false
	if data.phase=="spring" and data.turn!=1: return false
	if data.phase=="autumn" and data.turn not in range(15,20): return false
	if data.phase not in ["spring","autumn","plan","play","report","closed"] or data.turn not in range(1,25): return false
	if data.mode not in range(3) or data.goal not in range(3) or not data.players is Dictionary: return false
	if data.year not in [1,2,3] or not data.serial is int or data.serial<0: return false
	for key in ["partners","shared","pairs","read_index","targets","photos","schedule","fixtures","bonus","first_run","first_gift","last_walkoff"]:
		if not data[key] is Dictionary: return false
	for key in ["history","events","first_pair","fills","yearbook","school_history","reserve","cabinet","seen","picked","messages","turn_gain","members","registered","order","roles","training","seniors","pool","rotation","archives","games"]:
		if not data[key] is Array: return false
	if data.history.size()!=data.year-1 or data.members.size()<9 or data.captain not in data.members or data.focus_id not in data.members: return false
	if data.members.size()>24 or data.registered.size()>16 or data.training.size()!=3 or data.order.size()!=9 or data.roles.size()!=9: return false
	for uid in data.members+data.pool+data.seniors+data.order+data.reserve:
		if not data.players.has(uid): return false
	for uid in data.players:
		if not uid is int or uid>=data.next_id: return false
		if not data.players[uid] is Dictionary: return false
		var p: Dictionary = data.players[uid]
		if not p.has_all(["id","name","grade","number","main","sub","xp","cap","log","fatigue","pitches","left","throw_left","vmax"]): return false
		if not p.log is Array or p.grade not in [1,2,3] or p.id!=uid or p.main not in Year.POS or not p.sub is Array or p.sub.size()>2: return false
		if not p.xp is Dictionary or not p.cap is Dictionary or not p.pitches is Array: return false
		if p.get("wish") not in range(9) or not p.fatigue is int or not p.name is String: return false
		for entry in p.log:
			if not entry is Dictionary or not entry.has_all(["year","turn","opponent","score","role","pitches","hits","pa","stat","xp"]): return false
			if entry.year not in range(1,data.year+1) or entry.turn not in Year.STAGES or not _score_valid(entry.score): return false
		for stat in Year.STATS:
			if p.get(stat) not in range(1,100) or not p.xp.get(stat) is int or not p.cap.get(stat) is int or p.cap[stat]<p[stat]: return false
	for uid in data.picked+data.seen:
		if uid not in data.pool: return false
	if data.picked.size()>6 or data.picked.size()+data.members.size()>24: return false
	for uid in data.pool:
		if uid in data.members or data.pool.count(uid)!=1: return false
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
	if not _references(y): return false
	var submitted: bool = not data.games.is_empty() and data.games.back().id==y.season_id()
	return submitted==(data.phase=="report")

func _score_valid(score) -> bool:
	return score is Array and score.size()==2 and score[0] is int and score[1] is int

func _references(y: Year) -> bool:
	var data := y.d
	var old := {}
	var game_ids := {}
	for n in range(1,data.year+1):
		if n<data.year and not data.history[n-1] is Dictionary: return false
		var book := y.season(n)
		if not book.has_all(["year","seed","schedule","games","defeat","wins","regional","national","hits","goal","training_gain",
			"partners","archives","seniors","yearbook","members","cabinet","first_hit","review"]): return false
		if book.year!=n or book.seed!=data.origin_seed+104729*(n-1) or not book.schedule is Dictionary: return false
		if not book.games is Array or not book.seniors is Array or not book.archives is Array or not book.partners is Dictionary: return false
		if not book.yearbook is Array or not book.members is Array or not book.cabinet is Array: return false
		if book.goal not in range(3) or book.defeat not in [0,7,8,9,11,12,13,14]: return false
		for uid in book.members:
			if uid not in data.players or uid in old or uid in book.seniors: return false
		for turn in Year.STAGES:
			if book.schedule.get(turn) not in Year.SCHOOLS: return false
		var latest := 0
		for game in book.games:
			if not game is Dictionary or not game.has_all(["turn","id","year","score","opponent","moment","appearances","lines","total","teams","winner","changes","title"]): return false
			if game.year!=n or game.turn not in Year.STAGES or game.turn<=latest: return false
			if game.opponent!=book.schedule[game.turn] or game.id!="year%d-%d-turn%d"%[n,book.seed,game.turn]: return false
			if game_ids.has(game.id) or not game.appearances is Dictionary or not _score_valid(game.score): return false
			if not game.teams is Array or game.teams.size()!=2 or not game.lines is Array or game.lines.is_empty(): return false
			if not game.moment is Dictionary or game.moment.get("game")!=game.id or not game.moment.get("involved") is Array: return false
			if not game.get("last_pitches",[]) is Array or not game.get("final_pitch",{}) is Dictionary: return false
			for pitch in game.get("last_pitches",[]):
				if not pitch is Dictionary or not pitch.has_all(["pitch","kind","pos","call","batter","pitcher","id"]): return false
				if pitch.id!=19 or not pitch.pos is Vector3 or pitch.kind not in range(7): return false
			if not _content_valid(game): return false
			for uid in game.appearances:
				if not data.players.has(uid) or old.has(uid) or (game.turn>14 and uid in book.seniors): return false
			latest = game.turn
			game_ids[game.id] = n
		if n==data.year and latest>data.turn: return false
		for gid in book.yearbook:
			if game_ids.get(gid)!=n: return false
		for uid in book.seniors:
			if old.has(uid) or uid not in data.players or uid in data.members: return false
			old[uid] = true
		var recipients := []
		for uid in book.partners:
			var hand = book.partners[uid]
			if uid not in book.seniors or not hand is Dictionary or hand.get("to") not in book.members or hand.get("type") not in range(9): return false
			if hand.to in recipients: return false
			recipients.append(hand.to)
		if n<data.year or data.phase=="closed":
			if book.archives.size()!=book.seniors.size(): return false
		for i in book.archives.size():
			var page = book.archives[i]
			if i>=book.seniors.size() or not page is Dictionary or page.get("id")!=book.seniors[i] or not page.get("clips") is Array: return false
			if not page.has_all(["gift","name","number","to","last"]) or not page.last is Dictionary: return false
			if page.to!=book.partners.get(page.id,{}).get("to",0): return false
			var log: Array = data.players[page.id].log
			if page.last!=({} if log.is_empty() else log.back()): return false
			for clip in page.clips:
				if not clip is Dictionary or clip.get("game") not in game_ids: return false
	for uid in data.bonus:
		var gift = data.bonus[uid]
		if uid not in data.members+data.seniors or not gift is Dictionary or gift.get("from") not in old or gift.get("type") not in range(9) or gift.get("xp")!=10: return false
	for info in [data.first_run,data.last_walkoff]:
		if info.size() and (not info.has_all(["game","title","year","opponent"]) or game_ids.get(info.game)!=info.year): return false
	if data.first_run.size() and not data.first_run.has("run"): return false
	if data.last_walkoff.size() and (not data.last_walkoff.has_all(["inning","batter"]) or not _score_valid(data.last_walkoff.get("score"))): return false
	if data.first_gift.size() and (data.first_gift.get("from") not in old or data.first_gift.get("to") not in data.players or not data.first_gift.has_all(["gift","year","type"])): return false
	if data.first_pair.size() not in [0,2]: return false
	for uid in data.first_pair:
		if uid not in data.players: return false
	for key in data.photos:
		var pair = data.photos[key]
		if not pair is Array or pair.size()!=2 or pair[0] not in data.players or pair[1] not in data.players: return false
		if key!=y.pair_id(pair[0],pair[1]) or data.pairs.get(key,0)<9: return false
	for key in data.targets:
		var target = data.targets[key]
		if not target is Dictionary or target.get("kind") not in [-1,0,1] or not target.get("done") is bool: return false
	for e in data.events:
		if not e is Dictionary or not e.has_all(["code","id","day","year","players","priority","until","game","title","note","text"]): return false
		if not e.players is Array or (e.game!="" and not game_ids.has(e.game)): return false
		if not e.code is String or e.year not in range(1,data.year+1) or not e.day is int or e.day<1 or e.day>y.day() or not e.until is int: return false
		if e.code.begins_with("story/")!=e.has("actor"): return false
		if e.has("actor"):
			if e.actor not in Year.CAST or e.get("reply") not in [-1,0,1] or not e.get("branch") is String: return false
			if e.code!="story/%d/"%e.actor+e.branch or (e.actor!=6 and e.players!=[e.actor]): return false
			if e.game!="" and game_ids[e.game]>e.year: return false
		elif e.game!="" and game_ids.get(e.game)!=e.year: return false
		if e.code=="battery" and (e.game=="" or y.find_game(e.game).get("last_pitches",[]).is_empty()): return false
		if y.pair_key(e)!="" and y.pair_key(e) not in data.targets: return false
		for uid in e.players:
			if not data.players.has(uid): return false
	return true

# Older receipts have no opposition snapshot or per-pitch story facts.
func _content_valid(game: Dictionary) -> bool:
	if not game.has("facts"): return not game.has("opposition") and not game.has("film")
	var facts = game.facts
	if not facts is Dictionary or not game.get("opposition") is Dictionary or not game.get("film") is Dictionary: return false
	if not game.total is int or not facts.get("baits") is Array or facts.baits.size()>2: return false
	for field in ["advance","loaded","miss","stop","ph"]:
		if not facts.get(field) is int or facts[field]<0 or facts[field]>game.total: return false
	if facts.advance and (facts.get("runner") not in game.appearances or 14 not in game.appearances): return false
	if facts.ph and 24 not in game.appearances: return false
	for dot in facts.baits:
		if not dot is Dictionary or not dot.get("pos") is Vector3 or dot.get("kind") not in range(7): return false
		if not dot.get("pitch") is int or dot.pitch<1 or dot.pitch>game.total: return false
	var report: Dictionary = game.opposition
	if not report.get("conserve") is bool: return false
	var expected := Year.Rivals.report(Year.SCHOOLS.find(game.opponent),game.year)
	expected.conserve = report.conserve
	if report!=expected or (report.conserve and report.key!="00-05"): return false
	if facts.has("ace"):
		if report.key!="00-05" or not facts.ace is Dictionary or not facts.ace.get("spent") is bool: return false
		if not facts.ace.get("pitches") is int or facts.ace.get("conserve")!=report.conserve: return false
	return true

# P6a had exactly one year. Upgrade a decoded copy only. No unrecorded
# pitch, appearance or partnership is inferred from a final score.
func _upgrade(data: Dictionary) -> bool:
	if not data.has_all(["seed","games","players","archives","partners","members","seniors","turn","phase"]): return false
	if not data.players is Dictionary or not data.games is Array or not data.archives is Array: return false
	data.merge({"year":1,"origin_seed":data.seed,"history":[],"events":[],"read_index":{},"targets":{},
		"first_run":{},"last_walkoff":{},"first_pair":[],"first_gift":{},"photos":{},"fills":[]},true)
	# Early P6a checkpoints have text-only turning points and no shared drill counter.
	if not data.has("shared"): data.shared = {}
	for uid in data.players:
		var p = data.players[uid]
		if not p is Dictionary or not p.get("log") is Array: return false
		for item in p.log:
			if not item is Dictionary: return false
			item.year = 1
	for game in data.games:
		if not game is Dictionary or not _score_valid(game.get("score")): return false
		game.year = 1
		if not game.get("moment") is Dictionary or not game.has("id"): return false
		if not game.moment.has("game"): game.moment.game = game.id
		if game.score[0]+game.score[1]>0 and data.first_run.is_empty():
			data.first_run = {"game":game.get("id",""),"year":1,"title":game.get("title",""),"opponent":game.get("opponent",""),"run":""}
	for item in data.archives:
		if not item is Dictionary or not item.get("last") is Dictionary or not item.has_all(["id","gift","to"]): return false
		if item.last.size(): item.last.year = 1
		if not item.get("clips") is Array: return false
		for point in item.clips:
			if not point is Dictionary: return false
			if point.has("game"): continue
			var matches := []
			for game in data.games:
				var candidate: Dictionary = game.moment.duplicate()
				candidate.erase("game")
				if candidate==point: matches.append(game.id)
			if matches.size()!=1: return false
			point.game = matches[0]
		if item.get("to",0) and data.first_gift.is_empty() and data.partners is Dictionary and data.partners.has(item.id):
			if not data.partners[item.id] is Dictionary: return false
			data.first_gift = {"year":1,"from":item.id,"to":item.to,"type":data.partners[item.id].get("type",0),"gift":item.gift}
	return true

# Preview P6b files recorded the game's last pitcher instead of Lin's
# pitches. Retain the result and clip without attributing those pitches.
func _upgrade_b(data: Dictionary) -> bool:
	if not data.get("history") is Array or not data.get("events") is Array: return false
	for book in data.history+[data]:
		if not book is Dictionary or not book.get("games") is Array: return false
		for game in book.games:
			if not game is Dictionary: return false
			if game.has("walkoff_batter") or game.has("first_side"): continue
			if not game.get("last_pitches") is Array: continue
			if not game.last_pitches.any(func(p): return p is Dictionary and p.get("id")==6): continue
			game.last_pitches = []
			game.final_pitch = {}
			for e in data.events:
				if e is Dictionary and e.get("game")==game.get("id") and e.get("code")=="battery":
					e.code = "legacy_battery"
					e.title = "旧记分簿"
					e.text = "这场比赛的末球投手无法核实，记分簿里只留了战报。"
					e.note = e.text
	return true

func _read(file: String) -> Dictionary:
	if not FileAccess.file_exists(file): return {}
	var decoder := JSON.new()
	if decoder.parse(FileAccess.get_file_as_string(file))!=OK: return {}
	var blob = decoder.data
	if not blob is Dictionary or blob.get("mode")!="qingxi-year": return {}
	if not (blob.get("version") is float or blob.get("version") is int): return {}
	if blob.version>VERSION or (blob.version==VERSION and blob.get("content")!=CONTENT):
		protected = true
		warning = "存档来自更新版本，请使用新版游戏。"
		return {}
	var v := int(blob.get("version",0))
	if v not in EDITIONS or blob.get("content")!=EDITIONS[v]: return {}
	var raw := str(blob.get("payload",""))
	if raw.sha256_text()!=blob.get("check"): return {}
	# No object decoding. Preserve integer player IDs as dictionary keys.
	var data = Marshalls.base64_to_variant(raw,false)
	if not data is Dictionary or data.get("serial")!=blob.get("last"): return {}
	if v==1 and not _upgrade(data): return {}
	if v==2 and not _upgrade_b(data): return {}
	if not valid(data): return {}
	read_version = v
	migrated = v<VERSION
	timestamp = str(blob.get("saved",""))
	return data

func restore() -> Year:
	warning = ""
	migrated = false
	protected = false
	var data := _read(path)
	if data.is_empty() and not protected:
		data = _read(path+".bak")
		if not data.is_empty(): warning = "已从上一次校队备份恢复。"
		elif not protected and (FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak")):
			protected = true
			warning = "校队档案校验未通过，已保留原文件。"
	if data.is_empty(): return null
	if migrated and warning=="": warning = "已载入 %s 进度，首次保存时保留旧档副本。"%EDITIONS[read_version].get_slice("-",0)
	var y := Year.new()
	y.d = data
	return y

func _keep_legacy(dir: DirAccess, source: String) -> bool:
	if not migrated: return true
	var original := path+".v%d"%read_version
	return FileAccess.file_exists(original) or dir.copy(source,original)==OK

func store(y: Year) -> bool:
	if protected or not valid(y.d): return false
	var raw := Marshalls.variant_to_base64(y.d,false)
	var f := FileAccess.open(path+".new",FileAccess.WRITE)
	if not f: return false
	f.store_string(JSON.stringify({"mode":"qingxi-year","version":VERSION,"content":CONTENT,
		"saved":Time.get_datetime_string_from_system(true),"last":y.d.serial,"payload":raw,"check":raw.sha256_text()}))
	f.close()
	if _read(path+".new").is_empty(): return false
	var dir := DirAccess.open(path.get_base_dir())
	var previous := _read(path)
	if protected: return false
	if not previous.is_empty():
		if not _keep_legacy(dir,path): return false
		if dir.copy(path,path+".bak")!=OK: return false
	elif FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak"):
		if _read(path+".bak").is_empty(): return false
		if not _keep_legacy(dir,path+".bak"): return false
	if dir.rename(path+".new",path)!=OK: return false
	migrated = false
	return true
