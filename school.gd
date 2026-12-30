## P6b/P6c. School menus work on detached records. A restored season never
## reuses a live fixture and rehearsal never writes to the career umpire.
extends "res://club.gd"
const EXTRA := {"files":"存档","mail":"队务","annals":"校史","next_year":"进入下一学年","memories":"三年纪念册",
	"file_mode":"操作","slot1":"手动档 1","slot2":"手动档 2","slot3":"手动档 3",
	"year_step":"学年","past_game":"战报","past_player":"毕业生","past_clip":"收藏球","photos":"合照",
	"chapter_step":"纪念页","mail_step":"队务","unread":"下一封未读","read":"标为已读","plan_together":"约好再合练",
	"play_together":"约好同场","bullpen":"再投一遍","pitch_log":"把前两球翻出来","flip":"下一页","return_log":"回到队务"}
const DESK_TABS := ["files","mail","stories","scouting","annals"]
const CONTENT_ACTIONS := {"stories":"人物册","scouting":"球探手册","honors":"荣誉墙","detail":"人物回信","profile_step":"人物",
	"scene_step":"往事","pencil":"暗号本","film":"挥棒录像","league":"赛事","school_step":"学校","visitor_step":"棒次",
	"view_team":"当场阵容","open_mentor":"选择接棒人","read_story":"收好短笺"}
var content_from := ""
var content_cursor := 0
var cast_index := 0
var scene_index := 0
var school_index := 0
var visitor_index := 0
var dossier := {}
var frozen_lineup := false
var content_check := ""
var slots := []
var load_mode := false
var slot_no := 0
var return_desk := ""
var desk_cursor := 0
var viewed_year := 1
var student_index := 0
var game_index := 0
var note_index := 0
var page_index := 0
var exercise_record: Match.Tape
var source_album := ""

func _open_year() -> void:
	if content_check=="":
		content_check = Year.Rivals.problem()
		if content_check=="": content_check = "ok"
	if content_check!="ok":
		tell("校队名单错误  "+content_check)
		return
	super()

func _title() -> void:
	exercise_record = null
	super()

func body_items() -> Array:
	var list := super.items()
	if page=="club_album" and chosen and year.photo_friends(chosen).size(): list.insert(list.size()-1,"photos")
	if page=="club_closed":
		list.push_front("next_year" if year.d.year<3 else "memories")
	if page=="club_report" and year.d.phase=="report": list.append("files")
	return list

func items() -> Array:
	match page:
		"club_files": return ["file_mode","slot1","slot2","slot3","start_over","back"]
		"club_file_confirm": return ["back","ok"]
		"club_annals": return ["year_step","past_game","past_player","honors","stories","back"]
		"club_honors": return ["year_step","back"]
		"club_people":
			var actions := ["profile_step"]
			var e := story_entry()
			if year.chapters(actor()).size()>1: actions.append("scene_step")
			if year.can_answer(e): actions.append_array(["reply_a","reply_b"])
			elif e.size() and e.id not in year.d.read_index: actions.append("read_story")
			if actor()==13 and year.pencil_marks().size(): actions.append("pencil")
			if actor()==24 and year.film().size(): actions.append("film")
			return actions+["back"]
		"club_pencil": return ["open_mentor","back"] if year.d.phase=="plan" and 13 in year.d.seniors else ["back"]
		"club_scouting": return ["visitor_step","back"] if frozen_lineup else ["league","school_step","visitor_step","back"]
		"club_old_game":
			var buttons := ["back"]
			var row := past_game()
			if row.has("clip"): buttons.append("watch")
			if row.has("opposition"): buttons.append("view_team")
			if row.lines.size()>18: buttons.append("more_innings")
			return buttons
		"club_old_player":
			var buttons := ["back"]
			var record := past_student()
			if record.clips.size(): buttons.append("past_clip")
			if record.id in Year.CAST: buttons.append("stories")
			if year.photo_friends(record.id).size(): buttons.append("photos")
			return buttons
		"club_memories": return ["chapter_step","flip","annals","back"]
		"club_photo": return ["flip","back"] if year.photo_friends(photo_owner()).size()>1 else ["back"]
		"club_mail":
			var buttons := ["mail_step","unread"]
			var e := note()
			if e.size():
				if e.has("actor"): buttons.append("detail")
				if year.can_promise(e): buttons.append_array(["plan_together","play_together"])
				if e.code=="battery" and year.long_story(note_index):
					var log := year.find_game(e.game)
					if log.get("final_pitch",{}).size(): buttons.append("bullpen")
					if log.get("last_pitches",[]).size(): buttons.append("pitch_log")
				buttons.append("read")
			buttons.append("back")
			return buttons
		"club_pitch_log": return ["return_log"]
		"club_home","club_closed","club_before","club_recruit":
			return body_items()+DESK_TABS
		"practice_result":
			if exercise_record: return ["repeat","end_drill"]
	return body_items()

func label(id: String) -> String:
	if id in CONTENT_ACTIONS: return CONTENT_ACTIONS[id]
	if id in ["reply_a","reply_b"]: return Year.dialogue(story_entry())[0 if id=="reply_a" else 2]
	if id=="next_year": return "进入"+Year.year_name(year.d.year+1)
	if id=="mail":
		var unread := unread_count()
		return "队务" if not unread else "队务 %d"%unread
	if id=="read" and note().id in year.d.read_index: return "已读"
	if id=="pitch_log" and year.find_game(note().game).last_pitches.size()<3: return "看看第一球"
	if id=="end_drill" and exercise_record: return "回到队务"
	if id in EXTRA: return EXTRA[id]
	return super(id)

func value(id: String) -> String:
	match id:
		"profile_step": return Year.NAMES[actor()]
		"scene_step": return "%d / %d"%[scene_index+1,year.chapters(actor()).size()]
		"league": return "地区" if school_index<7 else "全国"
		"school_step": return Year.SCHOOLS[school_index]
		"visitor_step": return "%d / 9"%(visitor_index+1)
		"year_step": return Year.year_name(viewed_year)
		"past_game": return past_game().title if year.season(viewed_year).games.size() else "无比赛"
		"past_player": return past_student().name if year.season(viewed_year).archives.size() else "未毕业"
		"past_clip": return "%d / %d"%[clip_index+1,past_student().clips.size()]
		"file_mode": return "读取" if load_mode else "保存"
		"chapter_step": return "%d / 3"%(page_index+1)
		"mail_step": return "%d / %d"%[note_index+1,year.d.events.size()] if year.d.events.size() else "暂无"
	return super(id)

func change(id: String, by: int) -> void:
	match id:
		"profile_step":
			cast_index = posmod(cast_index+by,Year.CAST.size())
			scene_index = 0
			_menu(page)
		"scene_step":
			scene_index = posmod(scene_index+by,year.chapters(actor()).size())
			_menu(page,1)
		"league","school_step":
			if id=="league": school_index = 7 if school_index<7 else 0
			elif school_index<7: school_index = posmod(school_index+by,7)
			else: school_index = 7+posmod(school_index-7+by,15)
			_scout()
		"visitor_step": visitor_index = posmod(visitor_index+by,9)
		"year_step":
			viewed_year = posmod(viewed_year-1+by,year.d.year)+1
			game_index = 0
			student_index = 0
		"past_game":
			var count: int = year.season(viewed_year).games.size()
			if count: game_index = posmod(game_index+by,count)
		"past_player":
			var count: int = year.season(viewed_year).archives.size()
			if count: student_index = posmod(student_index+by,count)
		"past_clip": clip_index = posmod(clip_index+by,past_student().clips.size())
		"file_mode": load_mode = not load_mode
		"chapter_step": page_index = posmod(page_index+by,3)
		"mail_step":
			if year.d.events.size(): note_index = posmod(note_index+by,year.d.events.size())
		_: super(id,by)
	ui.queue_redraw()

func _files() -> void:
	slots.clear()
	for i in range(1,4):
		var slot_file: Save = save_year.manual(i)
		var y := slot_file.restore()
		var info := {"warning":slot_file.warning,"protected":slot_file.protected,"saved":slot_file.timestamp,"occupied":y!=null}
		if y: info.merge({"year":y.d.year,"turn":y.d.turn,"phase":y.d.phase,"count":y.d.members.size(),"wins":y.d.wins})
		slots.append(info)
	_menu("club_files",slot_no)

func _confirm_file() -> void:
	var file: Save = save_year.manual(slot_no)
	var saved := file.restore()
	if file.protected:
		tell(file.warning)
		return
	if load_mode:
		if not saved:
			tell("这个位置没有可读存档")
			return
		saved.d.read_index.merge(year.d.read_index)
		if not save_year.store(saved):
			tell("自动档写入失败，已保留当前进度")
			return
		_title()
		year = saved
		_open_year()
		tell("已从手动档 %d 恢复"%slot_no if file.warning=="" else file.warning)
	else:
		if not file.store(year):
			tell("手动档未写入，请检查磁盘空间")
			return
		_files()
		tell("已写入手动档 %d"%slot_no)

func _new_career() -> void:
	var fresh := Year.new()
	fresh.start(new_source if new_source else int(Time.get_unix_time_from_system()),year.d.read_index)
	if not save_year.store(fresh):
		tell("无法写入自动档，保留原生涯")
		return
	_title()
	year = fresh
	_open_year()

func note() -> Dictionary:
	return year.d.events[note_index] if note_index in range(year.d.events.size()) else {}

func unread_count() -> int:
	var count := 0
	for e in year.d.events:
		if e.id not in year.d.read_index: count+=1
	return count

func past_game() -> Dictionary:
	return year.season(viewed_year).games[game_index]

func past_student() -> Dictionary:
	return year.season(viewed_year).archives[student_index]

func photo_owner() -> int:
	return chosen if source_album=="club_album" else past_student().id

func _practice_memory() -> void:
	banner_left = 0
	var log := year.find_game(note().game)
	exercise_record = Fixture.Clips.restore(log.final_pitch)
	if not exercise_record:
		tell("片段不可用，请查看过板点记录")
		return
	mode_name = "rehearse"
	quick = Match.new(cards[0].release_point,Players.RELEASE)
	quick.setup(1,0,opt,year.d.seed)
	var team: int = exercise_record.pitcher.school
	quick.practice_pitch(team,0,0,0,exercise_record.pitch)
	quick.row = exercise_record.row.duplicate(true)
	quick.pitcher_row = exercise_record.pitcher.duplicate(true)
	quick.origin = exercise_record.pitch.samples[0]
	quick.match_state.teams[0] = log.opponent
	_enter_pitch()

func _done_practice() -> void:
	exercise_record = null
	quick = null
	duel = null
	session = null
	mode_name = "match"
	_menu("club_mail")

func _return_desk() -> void:
	_menu(return_desk,desk_cursor)

func _back() -> void:
	match page:
		"club_files","club_mail","club_annals": _return_desk()
		"club_people","club_scouting": _menu(content_from,content_cursor)
		"club_pencil": _menu("club_people")
		"club_honors": _menu("club_annals")
		"club_file_confirm": _files()
		"club_pitch_log": _menu("club_mail")
		"club_memories": _menu("club_closed")
		"club_photo": _menu(source_album)
		"club_old_game","club_old_player": _menu("club_annals")
		_: super()

func choose(id: String) -> void:
	if exercise_record:
		if id=="repeat":
			_practice_memory()
			return
		if id=="end_drill":
			_done_practice()
			return
	if page=="club_replace" and id=="ok":
		_new_career()
		return
	if page.begins_with("club_") and _content_action(id): return
	if id in DESK_TABS and page.begins_with("club_"):
		return_desk = page
		desk_cursor = cursor
		match id:
			"files":
				load_mode = false
				slot_no = 0
				_files()
			"mail":
				note_index = 0
				_menu("club_mail")
			"annals":
				viewed_year = year.d.year
				student_index = 0
				game_index = 0
				_menu("club_annals")
		return
	if page=="club_mail" and id.begins_with("letter_"):
		note_index = int(id.get_slice("_",1))
		_menu(page)
		return
	if page=="club_annals" and id.begins_with("summer_"):
		change("year_step",int(id.get_slice("_",1))-viewed_year)
		return
	if id=="back" and page.begins_with("club_"):
		_back()
		return
	match page:
		"club_file_confirm":
			if id=="ok": _confirm_file()
			else: super(id)
		"club_files":
			if id=="file_mode": change(id,1)
			elif id.begins_with("slot"):
				slot_no = int(id.right(1))
				var info: Dictionary = slots[slot_no-1]
				if info.protected: tell(info.warning)
				elif load_mode and not info.occupied: tell("这个位置没有可读存档")
				elif not load_mode and not info.occupied: _confirm_file()
				else: _menu("club_file_confirm")
			else: super(id)
		"club_closed":
			if id=="next_year":
				if year.next_year():
					_checkpoint()
					_open_year()
			elif id=="memories":
				page_index = 0
				_menu("club_memories")
			else: super(id)
		"club_memories":
			if id=="flip" or id=="chapter_step": change("chapter_step",1)
			else: super(id)
		"club_annals":
			if id=="year_step": change(id,1)
			elif id=="past_game":
				if year.season(viewed_year).games.is_empty(): tell("本学年还没有比赛")
				else:
					inning_page = 0
					_menu("club_old_game")
			elif id=="past_player":
				if year.season(viewed_year).archives.is_empty(): tell("毕业后开放本届相册")
				else:
					clip_index = 0
					_menu("club_old_player")
			else: super(id)
		"club_old_game":
			if id=="watch": _play_saved(past_game())
			elif id=="more_innings": inning_page = posmod(inning_page+1,ceili(past_game().lines.size()/18.))
			else: super(id)
		"club_album","club_old_player":
			if id=="photos":
				source_album = page
				page_index = 0
				_menu("club_photo")
			elif id=="past_clip": _play_saved(year.find_game(past_student().clips[clip_index].game))
			else: super(id)
		"club_photo":
			if id=="flip": page_index = posmod(page_index+1,year.photo_friends(photo_owner()).size())
			else: super(id)
		"club_mail":
			match id:
				"mail_step": change(id,1)
				"unread":
					if unread_count()==0: tell("所有队务都已读完")
					else:
						change("mail_step",1)
						while note().id in year.d.read_index: change("mail_step",1)
				"plan_together","play_together","read","pitch_log","bullpen":
					year.mark_read(note_index)
					if id in ["plan_together","play_together"]:
						year.promise(note_index,int(id=="play_together"))
						cursor = 0
					_checkpoint()
					if id=="pitch_log": _menu("club_pitch_log")
					if id=="bullpen": _practice_memory()
				_: super(id)
		"club_pitch_log":
			if id=="return_log": _back()
			else: super(id)
		_: super(id)
	ui.queue_redraw()

func actor() -> int:
	return Year.CAST[cast_index]

func story_entry() -> Dictionary:
	var list := year.chapters(actor())
	return list[scene_index] if scene_index in range(list.size()) else {}

func _scout() -> void:
	dossier = year.opposition(school_index,year.d.year)
	visitor_index = dossier.order.find(6)

func _content_action(id: String) -> bool:
	if id in ["stories","detail","scouting","view_team"]:
		content_from = page
		content_cursor = cursor
	if id=="stories" or id=="detail":
		cast_index = Year.CAST.find(note().actor) if id=="detail" else Year.CAST.find(past_student().id) if page=="club_old_player" else 0
		scene_index = year.chapters(actor()).find(note()) if id=="detail" else 0
		_menu("club_people")
	elif id=="scouting" or id=="view_team":
		frozen_lineup = id=="view_team"
		if frozen_lineup:
			dossier = past_game().opposition
			school_index = dossier.rival
			visitor_index = dossier.order.find(6)
		else:
			var t := year.upcoming()
			school_index = Year.SCHOOLS.find(year.d.schedule[t]) if t else 0
			_scout()
		_menu("club_scouting")
	elif id in ["profile_step","scene_step","visitor_step","school_step","league"]: change(id,1)
	elif id=="honors": _menu("club_honors")
	elif id=="pencil": _menu("club_pencil")
	elif id=="open_mentor":
		_list_page("club_hand")
		chosen = 13
		cursor = items().find("person_13")
	elif id=="film":
		banner_left = 0
		_play_saved({"clip":year.film()})
	elif id in ["reply_a","reply_b","read_story"]:
		var entry := story_entry()
		if id=="read_story": year.mark_read(year.d.events.find(entry))
		else: year.answer(actor(),entry.id,int(id=="reply_b"))
		_checkpoint()
		_menu(page)
	elif page=="club_people" and id.begins_with("cast_"):
		change("profile_step",int(id.get_slice("_",1))-cast_index)
	elif page=="club_scouting" and id.begins_with("visitor_"):
		change("visitor_step",int(id.get_slice("_",1))-visitor_index)
	else: return false
	ui.queue_redraw()
	return true
