## Main-scene career controller. The calendar and the active match are
## intentionally separate. Only a final receipt can update the school year.
extends "res://showcase.gd"
const Year = preload("res://career/year.gd")
const Save = preload("res://career/year_save.gd")
const Fixture = preload("res://career/fixture.gd")
const CLUB_LABELS := {"meeting":"部室交流","try_drill":"安排这组训练","club":"校队生涯","train_team":"训练安排","arrange":"先发与守位","players":"队员档案",
	"calendar":"赛历与战报","skipper":"队长","rotation":"投手轮值","goal":"年度目标","end_turn":"确认本回合",
	"admit":"确认招新","scout":"查看能力","inspect_more":"追加考察","reserve":"预约下个打席","speedup":"模拟速度",
	"scheme":"比赛方式","focused":"指定球员","year_play":"开始比赛","apply_line":"确认阵容","best":"自动排阵",
	"prev_page":"上一页","next_page":"下一页","slot":"时段","course_type":"项目","clear":"清空本组",
	"ok":"确认","register":"变更登记","hand":"学长传承","handover":"接棒人","gift":"专项",
	"next_turn":"回到校队","more_innings":"逐局翻页","stats":"本场记录","collect":"收藏转折球","album":"毕业相册","album_clip":"播放收藏","start_over":"重开三年生涯",
	"leave_club":"保存回标题","review_year":"年度总结","substitute":"死球换人","let_go":"交还自动",
	"pause_auto":"暂停模拟","return_auto":"继续模拟","line_mode":"交换方式","new_year":"开始第一学年",
	"bench_more":"候补翻页","supplement":"紧急补招","sign":"秋季补招","return_home":"回校队主页",
	"turn_back":"重新安排","select_member":"查看档案","review_games":"往期比赛","coach":"建议分组"}
var year: Year
var save_year: Save
var fixture: Fixture
var chosen := 0
var sheet := 0
var slot := 0
var roster_page := 0
var draft := []
var positions := []
var line_index := 0
var switch_roles := false
var arrange_from := ""
var fast := false
var auto_time := 0.
var need_sub := false
var selection := -1
var inning_page := 0
var clip_index := 0
var new_source := 0

func _ready() -> void:
	super()
	if not profile: return
	var qa_dir := profile.path.get_base_dir()+"/"
	save_year = Save.new(qa_dir+"season-%d.json"%Time.get_ticks_usec() if qa else "")
	year = save_year.restore()

func _checkpoint() -> void:
	if not save_year.store(year): tell("本次未能保存进度，请先保留当前窗口")

func _title() -> void:
	if profile and cards.has(1):
		cards[1].pitcher.scale.x = 1
		cards[1]._readable(cards[1].pitcher,false)
		cards[1].pitcher.number_patch.text = "9"
	fixture = null
	need_sub = false
	super()

func _menu(which: String, at := 0) -> void:
	super(which,at)
	if which=="club_report": inning_page = 0
	if which in ["club_home","club_closed"] and banner.begins_with("已将本场"): banner_left = 0
	if which.begins_with("club_"):
		for c in cards.values(): c.visible = false
		tracking = false
		if which=="club_auto" and fixture: fixture.paused = false

func _open_year() -> void:
	if not year:
		if save_year.protected:
			tell(save_year.warning)
			return
		year = Year.new()
		year.start(new_source if new_source else int(Time.get_unix_time_from_system()))
		_checkpoint()
	if save_year.warning!="":
		tell(save_year.warning)
		save_year.warning = ""
	match year.d.phase:
		"spring","autumn": _list_page("club_recruit")
		"closed": _menu("club_closed")
		"play": _menu("club_before")
		"report":
			selection = year.d.games.size()-1
			_menu("club_report")
		_: _menu("club_home")

func _list_page(which: String) -> void:
	sheet = 0
	clip_index = 0
	chosen = 0
	_menu(which)
	if _members().size(): chosen = _members()[0]

func _members() -> Array:
	if not year: return []
	match page:
		"club_recruit": return year.d.pool
		"club_hand","club_album": return year.d.seniors
		"club_train","club_players": return year.d.members
	return []

func members_here() -> Array:
	return _members().slice(sheet*8,sheet*8+8)

func active_team() -> Year:
	return year

func bench_here() -> Array:
	var ids: Array = fixture.eligible if fixture else active_team().eligible()
	var rest := []
	for uid in ids:
		if uid not in draft and (not fixture or uid not in fixture.unavailable): rest.append(uid)
	return rest

func _list_actions() -> Array:
	var rows := []
	for uid in members_here(): rows.append("person_"+str(uid))
	if _members().size()>8: rows.append_array(["prev_page","next_page"])
	return rows

func items() -> Array:
	match page:
		"club_home":
			var list := ["train_team","arrange","players","calendar","skipper"]
			if year.meeting_available(): list.append("meeting")
			if year.d.turn<=6: list.append_array(["rotation","goal"])
			if year.d.seniors.size(): list.append("hand")
			if year.d.turn in [15,16,17,18,19] and not year.d.autumn and year.d.pool.size(): list.append("sign")
			if year.emergency_need()!="": list.append("supplement")
			return list+["end_turn","leave_club"]
		"club_recruit":
			var list := _list_actions()+["scout"]
			if not year.d.scouted: list.append("inspect_more")
			return list+["admit","back"]
		"club_train": return ["slot","course_type"]+_list_actions()+["coach","clear","back"]
		"club_players":
			var list := _list_actions()
			if year.d.turn in [5,6]: list.append("register")
			return list+["back"]
		"club_hand": return _list_actions()+["handover","gift","back"]
		"club_album": return _list_actions()+["album_clip","back"]
		"club_line":
			var list := []
			for i in 9: list.append("starter_"+str(i))
			for uid in bench_here().slice(roster_page*8,roster_page*8+8): list.append("bench_"+str(uid))
			if bench_here().size()>8: list.append("bench_more")
			if not fixture: list.append("line_mode")
			if not fixture: list.append("best")
			return list+["apply_line","back"]
		"club_calendar":
			var list := []
			for i in year.d.games.size(): list.append("record_"+str(i))
			return list+["back"]
		"club_meeting": return ["try_drill","back"]
		"club_confirm": return ["ok","turn_back"]
		"club_before": return ["scheme","focused","arrange","year_play","leave_club"]
		"club_auto": return ["reserve","scheme","substitute","speedup","pause_auto"]
		"club_break": return ["return_auto","reserve","scheme","substitute","quit"]
		"club_report":
			var list := ["next_turn"] if year.d.phase=="report" else ["back"]
			if fixture and quick==fixture and selection==year.d.games.size()-1: list.append_array(["watch","stats"])
			elif year.d.games[selection].has("clip"): list.append("watch")
			if year.d.phase=="report": list.append("collect")
			if year.d.games[selection].lines.size()>18: list.append("more_innings")
			return list
		"club_closed": return ["album","calendar","players","start_over","leave_club"]
		"club_replace","club_emergency": return ["back","ok"]
		"pause":
			if fixture: return ["resume","settings","history","substitute","let_go","quit"]
	return super()

func label(id: String) -> String:
	if id=="club" and year: return "校队生涯   ·   "+Year.year_name(year.d.year)+("总结" if year.d.phase=="closed" else "  "+Year.TIMES[year.d.turn-1])
	if id=="quit" and fixture: return "退出到赛前存档"
	if id=="reserve" and fixture and fixture.reserved: return "取消预约"
	if id=="substitute" and need_sub: return "取消换人预约"
	if id=="collect" and year and year.season_id() in year.d.yearbook: return "已收藏"
	if id=="back" and page=="club_recruit" and year.d.phase=="spring": return "保存回标题"
	if id=="back" and page=="club_train": return "完成安排"
	if id=="back" and page=="club_line": return "取消编辑"
	if id=="back" and page in ["club_replace","club_emergency"]: return "取消"
	if id in CLUB_LABELS: return CLUB_LABELS[id]
	return super(id)

func value(id: String) -> String:
	var team := active_team()
	if team:
		var data := team.d
		match id:
			"album_clip":
				var count := album_clips().size()
				return "%d / %d"%[posmod(clip_index,count)+1,count] if count else "无收藏"
			"slot": return ["第一时段","第二时段","第三时段"][slot]
			"course_type": return Year.COURSES[data.training[slot].type]
			"line_mode": return "调守位" if switch_roles else "调打序"
			"skipper": return team.player(data.captain).name
			"rotation": return team.player(data.rotation[0]).name if data.rotation.size() else "待登记"
			"goal": return Year.GOALS[data.goal]
			"focused": return team.player(data.focus_id).name
			"scheme":
				var idx: int = data.mode
				if fixture: idx = fixture.pending_mode if fixture.pending_mode>=0 else fixture.scheme
				return Year.MODES[idx]
			"speedup": return "加速" if fast else "正常"
			"gift": return Year.COURSES[team.handover(chosen)]
			"handover": return team.player(data.partners[chosen].to).name if data.partners.has(chosen) else "陈列柜"
	return super(id)

func _cycle(ids: Array, uid: int, by: int) -> int:
	return ids[posmod(ids.find(uid)+by,ids.size())] if ids.size() else 0

func change(id: String, by: int) -> void:
	var team := active_team()
	if not page.begins_with("club_"):
		super(id,by)
		return
	var data := team.d
	match id:
		"album_clip":
			if album_clips().size(): clip_index = posmod(clip_index+by,album_clips().size())
		"slot": slot = posmod(slot+by,3)
		"course_type":
			var group: Dictionary = data.training[slot]
			_warn(team.plan_type(slot,posmod(group.type+by,10)))
		"skipper": data.captain = _cycle(data.members,data.captain,by)
		"rotation":
			var pitchers := team.pitchers()
			team.set_rotation(_cycle(pitchers,data.rotation[0] if data.rotation.size() else 0,by))
		"goal": data.goal = posmod(data.goal+by,3)
		"focused": data.focus_id = _cycle(team.eligible(),data.focus_id,by)
		"scheme":
			if fixture:
				var current := fixture.pending_mode if fixture.pending_mode>=0 else fixture.scheme
				fixture.pending_mode = posmod(current+by,3)
				tell("下一打席开始采用"+Year.MODES[fixture.pending_mode])
			else: data.mode = posmod(data.mode+by,3)
		"line_mode": switch_roles = not switch_roles
		"speedup": fast = not fast
		"handover","gift":
			var options := team.mentor_choices(chosen)
			var uid: int = data.partners.get(chosen,{}).get("to",0)
			var kind := team.handover(chosen)
			if id=="handover": uid = _cycle(options,uid,by)
			else: kind = posmod(kind+by,9)
			if options.size()<2: tell("没有满足共同训练或正式出赛条件的后辈")
			elif id=="gift" and not uid: tell("先选一名接棒人")
			else: team.transfer(chosen,uid,kind)
	ui.queue_redraw()

func _warn(problem: String) -> bool:
	if problem=="": return false
	tell(problem)
	return true

func _move_sheet(by: int) -> void:
	sheet = posmod(sheet+by,ceili(_members().size()/8.))
	chosen = members_here()[0]
	_menu(page,items().find("person_"+str(chosen)))

func album_clips() -> Array:
	if chosen not in year.d.seniors: return []
	return year.d.archives[year.d.seniors.find(chosen)].clips

func _album_play() -> void:
	var clips := album_clips()
	if clips.is_empty():
		tell("这位毕业生没有参与已收藏的转折球")
		return
	var id: String = clips[posmod(clip_index,clips.size())].game
	_play_saved(year.find_game(id))

func _play_tape(recording: Match.Tape, automatic := false) -> void:
	if recording.board.size()==2:
		board_score.clear()
		for i in 2: board_rows[i].text = recording.board[i]
	super(recording,automatic)

func _play_saved(game_log: Dictionary) -> void:
	var saved := Fixture.Clips.restore(game_log.get("clip",{}))
	if saved: _play_tape(saved)
	else: tell("此回放无法读取，仍可查看文字记录")

func _player_click(uid: int) -> void:
	chosen = uid
	match page:
		"club_recruit": _warn(year.pick(uid))
		"club_train": _warn(year.toggle_training(slot,uid))
		"club_hand": change("handover",1)
		"club_album": _album_play()

func _edit() -> void:
	arrange_from = page
	line_index = -1
	switch_roles = fixture!=null
	roster_page = 0
	draft = (fixture.match_state.order[1] if fixture else active_team().d.order).duplicate()
	positions = (fixture.roles if fixture else active_team().d.roles).duplicate()
	_menu("club_line")

func _line_click(id: String) -> void:
	var n := int(id.get_slice("_",1))
	if id.begins_with("bench"):
		if line_index<0:
			tell("先选要换下的棒次")
			return
		draft[line_index] = n
		line_index = -1
		roster_page = 0
		cursor = maxi(0,mini(cursor,items().size()-1))
	elif line_index<0: line_index = n
	else:
		var old: int = line_index
		if not switch_roles:
			var first: int = draft[old]
			draft[old] = draft[n]
			draft[n] = first
		var prev: String = positions[old]
		positions[old] = positions[n]
		positions[n] = prev
		line_index = -1

func _close_line(apply: bool) -> void:
	if apply:
		if fixture:
			if _warn(fixture.apply_changes(draft,positions)): return
		else:
			if _warn(year.valid_line(draft,positions,year.eligible())): return
			var data := year.d
			if data.turn<=6:
				for uid in draft:
					if not data.registered.has(uid):
						if data.registered.size()>=16:
							for i in range(data.registered.size()-1,-1,-1):
								if data.registered[i] not in draft and data.registered[i] not in data.rotation:
									data.registered.remove_at(i)
									break
						data.registered.append(uid)
			data.order = draft.duplicate()
			data.roles = positions.duplicate()
			_checkpoint()
	if fixture: _dispatch()
	else: _menu(arrange_from)

func _suggest() -> void:
	var ids: Array = year.d.members.duplicate()
	ids.sort_custom(func(a,b): return year.player(a).fatigue>year.player(b).fatigue)
	for i in 3:
		if year.d.training[i].type!=10: year.d.training[i].ids.clear()
	for i in 3:
		var type: int = year.d.training[i].type
		if type==10: continue
		for uid in ids:
			var p := year.player(uid)
			if type==9 and p.fatigue<12: continue
			if type!=9 and p.fatigue>=60: continue
			if type in [6,7,8] and p.main!="P": continue
			if type<=2 and p.main=="P": continue
			year.toggle_training(i,uid)
			if year.d.training[i].ids.size()==6: break

func _new_fixture() -> void:
	_checkpoint()
	_begin_fixture(Fixture.new(cards[0].release_point,Players.RELEASE))

func _begin_fixture(game_fixture: Fixture) -> void:
	mode_name = "match"
	final_page = {}
	auto_mark.clear()
	fixture = game_fixture
	quick = fixture
	match_game = fixture
	fixture.open(active_team(),opt)
	park.set_light(opt.light)
	need_sub = false
	ground_tip = false
	auto_time = 0.
	_dispatch()

func _dispatch() -> void:
	if need_sub:
		need_sub = false
		_edit()
	elif fixture.human:
		_enter_pitch()
		banner_left = 0
		if fixture.signal_text!="": tell(fixture.signal_text)
	else:
		duel = fixture
		session = fixture
		if page!="club_auto": _menu("club_auto")

func _accept() -> void:
	if year.d.phase=="play" and year.accept_game(fixture.receipt()):
		final_page = fixture.report()
		_checkpoint()
	selection = year.d.games.size()-1

func _after_pitch() -> void:
	if fixture.match_state.finished:
		_accept()
		_menu("club_report")
		return
	fixture.next_pitch()
	_dispatch()

func _tick_auto(dt: float) -> void:
	auto_time -= dt
	if auto_time>0: return
	var until := Time.get_ticks_usec()+6500
	while page=="club_auto":
		fixture.cpu_batch(24)
		if fixture.settled>=0:
			if fixture.ruling.get("status")!="committed":
				_menu("club_break")
				tell("本球未能结算，可退出后从赛前档重试")
				return
			_after_pitch()
			auto_time = 0. if fast else 1.65 if fixture and fixture.signal_text!="" else .095
			return
		if Time.get_ticks_usec()>=until: break

func _process(dt: float) -> void:
	if page=="club_auto" and not frozen: _tick_auto(dt)
	super(dt)

func _finish_pitch() -> void:
	super()
	if fixture and fixture.match_state.finished: _accept()

func _suspend() -> void:
	if page=="club_auto":
		_menu("club_break")
	else: super()

func _request_sub() -> void:
	if fixture.may_change() and page not in ["pitch_result","change"]:
		_edit()
		return
	need_sub = not need_sub
	if need_sub: tell("本球判定后进入换人")
	if page=="pause": _resume()
	elif page=="club_break": _menu("club_auto")

func choose(id: String) -> void:
	if id=="exit" and page.begins_with("club_"):
		_checkpoint()
		super(id)
		return
	if page=="title" and id=="club":
		opt.last = STORED_TITLES.find(id)
		_save()
		_open_year()
		return
	if fixture and id in ["next_ball","next_half"]:
		if fixture.ruling.get("status")=="retry":
			super(id)
		elif id=="next_ball" and fixture.change_ends():
			_menu("change")
			deadline = 3.
		else: _after_pitch()
		return
	if fixture and id=="let_go":
		fixture.pending_mode = 2
		_resume()
		tell("本打席结束后交还自动")
		return
	if fixture and id=="substitute":
		_request_sub()
		return
	if not page.begins_with("club_"):
		super(id)
		return
	var d := active_team().d
	if id.begins_with("person_"):
		_player_click(int(id.get_slice("_",1)))
	elif id.begins_with("starter_") or id.begins_with("bench_") and id!="bench_more":
		_line_click(id)
	elif id.begins_with("record_"):
		selection = int(id.get_slice("_",1))
		_menu("club_report")
	else:
		match id:
			"meeting": _menu("club_meeting")
			"try_drill":
				if not _warn(year.schedule_meeting()):
					_checkpoint()
					_menu("club_home")
			"train_team":
				slot = 0
				_list_page("club_train")
			"players": _list_page("club_players")
			"hand": _list_page("club_hand")
			"album": _list_page("club_album")
			"calendar": _menu("club_calendar")
			"prev_page","next_page": _move_sheet(1 if id=="next_page" else -1)
			"scout": _warn(year.scout(chosen))
			"inspect_more":
				if not year.buy_scouting(): tell("先看完两人，并留空第三时段")
			"admit":
				year.finish_recruit()
				_checkpoint()
				_menu("club_home")
			"register":
				if not _warn(year.register(chosen)) and year.pitchers().size():
					year.set_rotation(d.rotation[0] if d.rotation[0] in year.pitchers() else year.pitchers()[0])
			"sign":
				d.phase = "autumn"
				_list_page("club_recruit")
			"supplement": _menu("club_emergency")
			"coach": _suggest()
			"clear": d.training[slot].ids.clear()
			"arrange": _edit()
			"best":
				var order := active_team().best_line(active_team().eligible())
				if not order.has(0):
					draft = order
					positions = Year.State.DEFAULT_DEFENSE[1].duplicate()
					line_index = -1
				else: tell("需要补招适任的投手或捕手")
			"bench_more":
				roster_page = posmod(roster_page+1,ceili(bench_here().size()/8.))
				_menu(page)
			"apply_line": _close_line(true)
			"end_turn":
				if not _warn(year.issues()): _menu("club_confirm")
			"ok":
				if page=="club_replace":
					year = null
					_open_year()
				elif page=="club_emergency":
					if not year.supplement(true): tell("没有可转为陪练的未登记球员")
					if year.emergency_need()=="": year.auto_line(year.eligible())
					_menu("club_home")
				elif not _warn(year.train_and_advance()):
					_checkpoint()
					_open_year()
			"year_play": _new_fixture()
			"reserve":
				fixture.reserved = not fixture.reserved
				if page=="club_break": _menu("club_auto")
			"pause_auto": _menu("club_break")
			"return_auto": _menu("club_auto")
			"stats":
				pause_from = "club_report"
				super("history")
			"collect":
				if year.collect():
					_checkpoint()
					tell("已将本场转折球记入学年相册")
			"next_turn":
				if year.advance_report():
					_checkpoint()
					_title()
					_open_year()
			"start_over": _menu("club_replace")
			"more_innings": inning_page = posmod(inning_page+1,ceili(d.games[selection].lines.size()/18.))
			"leave_club":
				_checkpoint()
				_title()
			"album_clip": _album_play()
			"watch":
				if fixture: super(id)
				else: _play_saved(d.games[selection])
			"quit": super(id)
			"back","turn_back": _back()
			_: change(id,1)
	ui.queue_redraw()

func _back() -> void:
	match page:
		"club_recruit":
			if year.d.phase=="spring": choose("leave_club")
			else:
				year.d.picked.clear()
				year.d.phase = "plan"
				_menu("club_home")
		"club_line": _close_line(false)
		"club_report":
			if year.d.phase=="report": choose("next_turn")
			else: _menu("club_calendar")
		"club_before","club_home","club_closed": choose("leave_club")
		"club_break": _menu("club_auto")
		"club_auto": _menu("club_break")
		"club_meeting","club_hand","club_train","club_calendar","club_players","club_album","club_confirm","club_emergency","club_replace":
			_checkpoint()
			_open_year()
		"history":
			if pause_from=="club_report": _menu("club_report")
			else: super()
		_: super()

func act(cmd: String) -> void:
	if cmd=="right" and page in ["club_recruit","club_hand","club_players","club_train","club_album"]:
		var keys := items()
		if keys[cursor].begins_with("person_"):
			var button: String = {"club_recruit":"scout","club_hand":"handover","club_players":"register","club_train":"slot","club_album":"album_clip"}[page]
			cursor = keys.find(button if keys.has(button) else "back")
			ui.queue_redraw()
			return
	if fixture and page=="" and cmd=="substitute":
		_request_sub()
	elif cmd=="book" and page=="history" and pause_from=="club_report":
		_menu("club_report")
	else: super(cmd)

func _unhandled_input(ev: InputEvent) -> void:
	if fixture and not frozen and page=="" and fixture.may_change() and ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode==KEY_L and KEY_L not in opt.keys.values():
		_request_sub()
		get_viewport().set_input_as_handled()
		return
	super(ev)
	if page in ["club_train","club_players","club_recruit","club_hand","club_album"]:
		var ids := items()
		if cursor>=0 and cursor<ids.size() and ids[cursor].begins_with("person_"):
			chosen = int(ids[cursor].get_slice("_",1))
