## P4 shell. Menus own flow only. Replay samples and training never write
## through the match's umpire. An existing match survives a lesson or a rematch prompt.
extends "res://live.gd"
const Match = preload("res://simulation/showcase.gd")
const BatReview = preload("res://simulation/batting_review.gd")
const Profile = preload("res://simulation/preferences.gd")
# Keep the existing settings file indices independent of the visual order.
const STORED_TITLES := ["quick","train","challenges","derby","settings","exit","club","tour"]
const TITLE_ITEMS := ["quick","train","challenges","derby","club","tour","settings","exit"]
const PAD_NAMES := {JOY_BUTTON_A:"A",JOY_BUTTON_B:"B",JOY_BUTTON_X:"X",JOY_BUTTON_Y:"Y",
	JOY_BUTTON_DPAD_UP:"↑",JOY_BUTTON_DPAD_DOWN:"↓",JOY_BUTTON_DPAD_LEFT:"←",JOY_BUTTON_DPAD_RIGHT:"→",
	JOY_BUTTON_LEFT_SHOULDER:"LB",JOY_BUTTON_RIGHT_SHOULDER:"RB",JOY_BUTTON_BACK:"View",JOY_BUTTON_LEFT_STICK:"LS",JOY_BUTTON_RIGHT_STICK:"RS"}
const LABELS := {"base1":"一垒","base2":"二垒","base3":"三垒","base4":"本垒","advance":"进垒",
	"return":"退回","all":"全选","bunt":"短打","focus":"集中","book":"记分簿","power":"强挥",
	"steal":"盗垒","jump":"飞扑或跳接","awake":"觉醒","alternate":"第二项觉醒","traits":"特长说明","watch":"回放"}
const REVIEW_ACTIONS := ["other_side","prev_pa","older","newer","next_pa","watch","rehearse","back"]
const LESSONS := ["听一颗","打一颗","放一颗"]
const ZONES := ["中路","左侧","右侧","高位","低位"]
const TRAIN_SPEED := ["原速","0.80 倍","0.65 倍"]
const LEVELS := ["标准","入门"]
var profile: Profile
var opt := {}
var quick: Match
var match_game: Match
var final_page := {}
var page := "title"
var cursor := 0
var mode_name := "match"
var settings_from := "title"
var pause_from := ""
var ask_from := ""
var pending := ""
var capture := ""
var banner := ""
var banner_left := 0.0
var trainer := 1
var course := 0
var area := 0
var speed := 0
var lesson := 0
var misses := 0
var pass_lesson := false
var review_index := 0
var bat_review: BatReview
var plate_card := []
var deadline := -1.0
var delivery := false
var cards := {}
var tutorial_from := "title"
var hint := ""
var ground_tip := false
var qa := false
var trial_probe: Node
const ParkSound = preload("res://actors/park_sound.gd")
const Stands = preload("res://actors/stands.gd")
var ambient: ParkSound
var replay_seed := 0
var last_mode := ""
var hero_time := 0.0
var spectators: Stands

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if "--qa" in args or "--p0" in args or "--p1-qa" in args or "--p2-qa" in args:
		fx.free()
		get_tree().change_scene_to_file.call_deferred("res://training.tscn")
		set_process(false)
		set_physics_process(false)
		return
	get_tree().auto_accept_quit = false
	var suite := "p4" if "--p4-soak" in args else ""
	for phase in ["p7a","p6d","p6c","p6b","p6a","p5","p4"]:
		if "--%s-qa"%phase in args:
			suite = phase
			break
	testing = suite!=""
	var trial := not testing and "--p7a-trial" in args
	qa = testing or trial
	var qa_profile := "res://.%s-captures/"%suite+("p4-bench.json" if suite=="p4" else "profile.json")
	if trial:
		var stamp := "%d-%d"%[Time.get_unix_time_from_system()*1000,OS.get_process_id()]
		qa_profile = "res://.p7a-captures/trials/"+stamp+"/profile.json"
	profile = Profile.new(qa_profile if qa else "")
	opt = profile.values if qa else profile.load_values()
	if testing and suite!="p5": opt.replays = false
	pad = opt.input==1
	ui.game = self
	for id in ["AwayLine","HomeLine"]:
		board_rows.append(park.find_child(id,true,false))
	add_child(fx)
	ambient = ParkSound.new()
	spectators = Stands.new()
	ambient.settings = opt
	add_child(ambient)
	add_child(spectators)
	cards[0] = lineup
	lineup.full_game = true
	var other := Actors.new()
	other.field_team = 1
	other.full_game = true
	other.name = "QingxiDefense"
	add_child(other)
	cards[1] = other
	other.visible = false
	Input.joy_connection_changed.connect(_pad_changed)
	_apply()
	_menu("welcome" if opt.first else "title",0 if opt.first else TITLE_ITEMS.find(STORED_TITLES[opt.last]))
	if profile.warning!="":
		tell(profile.warning)
	if trial or suite=="p7a":
		trial_probe = load("res://tests/p7a_trial.gd").new()
		add_child(trial_probe)
		trial_probe.attach(self,qa_profile.get_base_dir())
		if trial: tell("试玩记录已开启    ·    临时档，仅在本机保存")
	if testing:
		var probe: Node = load("res://tests/%s_runtime.gd"%suite).new()
		add_child(probe)
		probe.call_deferred("run",self,"--p4-soak" in args)

func _apply() -> void:
	if not testing and DisplayServer.get_name()!="headless":
		var desired := DisplayServer.WINDOW_MODE_FULLSCREEN if opt.display else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode()!=desired:
			DisplayServer.window_set_mode(desired)
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.00001,opt.master*.01)))
	for voice in fx.channels:
		voice.volume_db = -3+linear_to_db(maxf(.00001,opt.effects*.01))
	if quick:
		quick.prefs = opt.duplicate(true)
		quick.allow_focus = opt.focus
		if quick.exercise:
			quick.predict = opt.predict
		quick.rhythm = opt.rhythm
		quick.horizontal = opt.horizontal
		quick.auto_field = opt.auto
		quick.live.throws.manual = not quick.batting and not opt.auto

func _save() -> void:
	if not profile.save():
		tell(profile.warning if profile.warning else "本次设置只在当前运行有效")

func tell(text: String) -> void:
	banner = text
	banner_left = 2.4

func _menu(which: String, at := 0) -> void:
	page = which
	ambient.paused = which!=""
	if which=="change":
		ambient.say("change")
	elif which=="finish":
		hero_time = 0
		ambient.say("end")
	cursor = clampi(at,0,maxi(0,items().size()-1))
	deadline = -1
	capture = ""
	stick = Vector2.ZERO
	trigger = false
	if quick:
		quick.paused = which!=""
	if which in ["welcome","title","setup","card","training","finish","box","details","bat_review"]:
		tracking = false
		for card in cards.values():
			card.visible = false
	ui.hits.clear()
	ui.queue_redraw()

func items() -> Array:
	match page:
		"welcome": return ["begin","skip","display","master","input","easy"]
		"title": return TITLE_ITEMS
		"setup": return ["school","side","easy","features","light","lineup","back"]
		"card": return ["play","back"]
		"training": return ["work","trainer","course","zone","speed","predict","rhythm","learn","lab","back"]
		"settings": return ["display","size","contrast","opaque","guide","continuation","replays","assist","audio","keys","back"]
		"assist": return ["horizontal","auto","focus","rhythm","predict","dead","sensitivity","steady","flash","back"]
		"audio": return ["master","effects","ambient","voice","music","vibration","back"]
		"special_keys": return ["input","steal","jump","awake","alternate","traits","watch","restore","back"]
		"keys":
			var result := ["input"]
			result.append_array(Profile.PAD.keys() if opt.input else Profile.KEYBOARD.keys())
			return result+["special_keys","restore","back"]
		"pause":
			if mode_name=="match":
				return ["resume","settings","history","restart","quit"]
			return ["resume","settings","skip" if mode_name=="lesson" else "end_drill"]
		"confirm": return ["no","yes"]
		"history": return ["older","newer","guide","back"]
		"pitch_result": return ["next_ball"]
		"change": return ["next_half"]
		"finish": return ["report"]
		"box": return ["point","again","reverse","rehearse","title"]
		"details": return ["rehearse","back"]
		"drill_end": return ["another","back"]
		"lesson_result": return ["next_lesson","skip"]
		"practice_result": return ["repeat","end_drill"] if mode_name=="rehearse" else ["more","repeat","end_drill"]
	return []

func label(id: String) -> String:
	if page in ["keys","special_keys"] and LABELS.has(id):
		return LABELS[id]+"    ·    "+key_name(id,opt.input==1)
	var text := {"begin":"开始三步教学","skip":"跳过教学","quick":"快速比赛","train":"训练","exit":"退出",
		"settings":"设置","back":"返回","play":"开球","lineup":"确认对阵","school":"学校","side":"攻序",
		"easy":"难度","display":"画面","master":"主音量","input":"常用输入","work":"开始训练",
		"trainer":"投手","course":"球路","zone":"目标区域","speed":"球速演示","predict":"预示落点","rhythm":"挥棒节奏",
		"learn":"三步教学","lab":"专项训练与末局攻防","size":"菜单字号","contrast":"白球高对比","opaque":"深色字幕底",
		"guide":"操作与术语提示","continuation":"自动接续打击","assist":"操作辅助","audio":"音量与震动","keys":"按键配置","special_keys":"特色操作按键",
		"horizontal":"横向修正","auto":"自动传垒","focus":"集中慢速","dead":"摇杆死区","sensitivity":"准星灵敏度",
		"steady":"平稳镜头","flash":"击球闪光","effects":"效果","ambient":"环境","voice":"语音","music":"音乐",
		"vibration":"震动","restore":"恢复默认按键","resume":"继续","history":"记分簿","restart":"重新比赛",
		"quit":"回标题","no":"取消","yes":"确认","older":"上一球","newer":"下一球","next_ball":"继续",
		"next_half":"换边","report":"查看逐局统计","point":"展开转折球","again":"原阵容再战","reverse":"对调先后攻",
		"rehearse":"练这一球","title":"回标题","another":"再练一组","next_lesson":"继续" if pass_lesson else "再试一次",
		"more":"下一球","repeat":"原球重投","end_drill":("回到复盘" if last_mode=="bat_review" else "返回结算") if mode_name=="rehearse" else "结束训练"}
	return text.get(id,id)

func value(id: String) -> String:
	if page in ["keys","special_keys"] and LABELS.has(id):
		return ""
	match id:
		"display": return ["窗口","全屏"][opt.display]
		"input": return ["键盘和鼠标","手柄"][opt.input]
		"school": return ["白岬工业","青汐高中"][opt.school]
		"side": return ["先攻","后攻"][opt.side]
		"easy": return "强校" if opt.strong else LEVELS[int(opt.easy)]
		"trainer": return ["黑崎  左投","林川  右投"][trainer]
		"course": return "混投十球" if course==3 else Match.Pitch.LABELS[Match.TRAIN[trainer][course-1 if course>3 else course]]
		"zone": return "随机" if course==3 and area==0 else ZONES[area]
		"speed": return TRAIN_SPEED[speed]
		"size": return ["100%","125%","150%"][opt.size]
	if id in opt and not opt[id] is Dictionary:
		return ("开" if opt[id] else "关") if opt[id] is bool else str(opt[id])+"%"
	return ""

func key_name(action: String, joy: bool) -> String:
	var code := profile.code(action,joy)
	return PAD_NAMES.get(code,"键 "+str(code)) if joy else OS.get_keycode_string(code)

func change(id: String, by: int) -> void:
	if page in ["keys","special_keys"] and LABELS.has(id):
		capture = id
		return
	match id:
		"trainer": trainer = 1-trainer
		"course": course = posmod(course+by,8)
		"zone": area = posmod(area+by,5)
		"speed": speed = posmod(speed+by,3)
		"easy":
			var next := posmod((2 if opt.strong else int(opt.easy))+by,3)
			opt.easy = next==1
			opt.strong = next==2
			opt.auto = opt.easy
			opt.horizontal = opt.easy
		"size": opt.size = posmod(opt.size+by,3)
		"school","side","display","input": opt[id] = 1-opt[id]
		"dead": opt.dead = clampi(opt.dead+by*2,0,50)
		"sensitivity": opt.sensitivity = clampi(opt.sensitivity+by*10,40,200)
		_:
			if opt.has(id) and not opt[id] is Dictionary:
				if opt[id] is bool:
					opt[id] = not opt[id]
				else:
					opt[id] = clampi(opt[id]+by*10,0,100)
	_apply()
	_save()
	ui.queue_redraw()

func choose(id: String) -> void:
	if id.is_empty():
		return
	if page=="title" and id!="exit":
		opt.last = STORED_TITLES.find(id)
		_save()
	match id:
		"quick": _menu("setup")
		"lineup": _menu("card")
		"play","again","reverse":
			if id=="reverse":
				opt.side = 1-opt.side
			_new_match()
		"train": _menu("training")
		"title": _title()
		"begin","learn":
			tutorial_from = "title" if page=="welcome" else "training"
			opt.first = false
			_save()
			lesson = 0
			misses = 0
			_drill("lesson")
		"skip":
			opt.first = false
			_save()
			_title()
		"work": _drill("work")
		"rehearse":
			last_mode = page
			_drill("rehearse")
		"lab":
			get_tree().change_scene_to_file.call_deferred("res://training.tscn")
		"next_lesson":
			if pass_lesson:
				lesson += 1
				misses = 0
			if lesson>=3:
				_title()
				if tutorial_from=="title":
					_menu("setup")
			else:
				_lesson_pitch()
		"repeat": _lesson_pitch(quick.pitch)
		"more":
			if quick.group.size()>=10:
				_menu("drill_end")
			else:
				_lesson_pitch()
		"another": _drill(mode_name)
		"end_drill":
			if mode_name=="rehearse":
				quick = match_game
				duel = quick
				session = quick
				mode_name = "match"
				_menu(last_mode,REVIEW_ACTIONS.find("rehearse") if last_mode=="bat_review" else 0)
			elif quick.group.size()>0:
				_menu("drill_end")
			else:
				_title()
				_menu("training")
		"next_ball","next_half":
			if quick.match_state.finished:
				final_page = quick.report()
				_menu("finish")
			elif quick.change_ends() and id!="next_half":
				_menu("change")
				deadline = 3.0
			else:
				if quick.ruling.get("status")=="retry":
					quick.start()
				else:
					quick.ready_pitch()
				_enter_pitch()
				if opt.continuation and quick.batting and id!="next_half":
					deadline = 1.5
		"report": _menu("box")
		"point": _menu("details")
		"settings":
			settings_from = page
			_menu("settings")
		"assist","audio","keys","special_keys": _menu(id)
		"restore":
			opt.keys = {}
			opt.buttons = {}
			_save()
			tell("已恢复默认按键")
		"resume": _resume()
		"history":
			review_index = maxi(0,quick.match_state.version-1)
			_menu("history")
		"older","newer": review_index = clampi(review_index+(-1 if id=="older" else 1),0,maxi(0,quick.match_state.version-1))
		"restart","quit","exit":
			pending = id
			ask_from = page
			_menu("confirm")
		"no": _menu(ask_from)
		"yes":
			if pending=="exit":
				_close()
			elif pending=="restart":
				_new_match()
			else:
				_title()
		"back": _back()
		_: change(id,1)

func _close() -> void:
	frozen = true
	for player in fx.channels+[ambient.wind,ambient.cheer,ambient.voice]:
		player.stop()
	await get_tree().create_timer(.4).timeout
	get_tree().quit()

func _title() -> void:
	bat_review = null
	plate_card.clear()
	match_game = null
	quick = null
	duel = null
	session = null
	final_page = {}
	mode_name = "match"
	_menu("title",TITLE_ITEMS.find(STORED_TITLES[opt.last]))

func _back() -> void:
	match page:
		"settings": _menu(settings_from)
		"assist","audio","keys": _menu("settings")
		"special_keys": _menu("keys")
		"pause": _resume()
		"history": _menu("pause",2)
		"details": _menu("box")
		"confirm": _menu(ask_from)
		"card": _menu("setup",5)
		"drill_end":
			_title()
			_menu("training")
		"finish","box": _menu("box",items().size()-1 if page=="box" else 0)
		"title": choose("exit")
		"welcome": choose("skip")
		"pitch_result","practice_result","lesson_result","change": _suspend()
		_: _title()

func _new_match() -> void:
	bat_review = null
	_save()
	mode_name = "match"
	ground_tip = false
	match_game = Match.new(cards[0].release_point,Players.RELEASE)
	match_game.setup(opt.school,opt.side,opt,replay_seed)
	quick = match_game
	_enter_pitch()

func _drill(name_of_mode: String) -> void:
	mode_name = name_of_mode
	quick = Match.new(cards[0].release_point,Players.RELEASE)
	quick.setup(1,0,opt)
	_lesson_pitch()

func _lesson_pitch(copy: Match.Pitch=null) -> void:
	quick.prefs = opt.duplicate(true)
	if mode_name=="rehearse":
		var moment: Dictionary = final_page.sample
		if last_mode=="bat_review":
			moment = match_game.recorded[bat_review.current().entry.pitch-1]
		var before: Dictionary = moment.before
		quick.practice_pitch(0 if before.pitcher<10 else 1,0,0,speed,moment.pitch,-1,before.batter)
	elif mode_name=="lesson":
		quick.practice_pitch(1,2 if lesson==2 else 0,0,2 if misses>=3 else 0,null,lesson)
	else:
		quick.practice_pitch(trainer,course,area,speed,copy)
	_enter_pitch()

func _enter_pitch() -> void:
	plate_card = []
	if quick.batting and not quick.exercise:
		var state := quick.match_state
		plate_card = quick.ump.book.recent(state.plate,state.side,state.inning)
	duel = quick
	session = quick
	delivery = false
	hint = ""
	tracking = false
	trail.clear()
	fx.played.clear()
	for team in cards:
		cards[team].visible = team==quick.pitcher_row.get("school",int(not quick.pitcher_row.left))
	lineup = cards[quick.pitcher_row.get("school",int(not quick.pitcher_row.left))]
	_menu("")
	render_age(quick.t)

func _finish_pitch() -> void:
	var r := quick.ruling
	ambient.call_play(r)
	if mode_name=="lesson":
		pass_lesson = lesson==0 or (lesson==1 and quick.swing.hit) or (lesson==2 and r.call=="ball")
		if not pass_lesson:
			misses += 1
		_menu("lesson_result")
		return
	if quick.exercise:
		_menu("practice_result")
		return
	if r.status=="committed" and opt.guide:
		for out in r.outs:
			if out.kind in ["force","before_first"] and not opt.seen_force:
				hint = "封杀    跑者必须前进，守方持球先踩垒即可出局。"
				opt.seen_force = true
				_save()
				break
			if out.kind=="tag" and not opt.seen_tag:
				hint = "触杀    跑者没有被迫进垒，守方需要持球碰到他。"
				opt.seen_tag = true
				_save()
				break
	_menu("pitch_result")
	if hint=="" and r.status=="committed" and not quick.match_state.finished:
		deadline = 1.5 if r.completed else 1.15

func _suspend() -> void:
	if not quick or page not in ["","change","pitch_result","lesson_result","practice_result"]:
		return
	pause_from = page
	quick.focus.stop()
	_menu("pause")

func _resume() -> void:
	_menu(pause_from)

func _exit_tree() -> void:
	if profile:
		get_tree().auto_accept_quit = true

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and profile and not frozen:
		if page!="confirm":
			if page=="":
				_suspend()
			choose("exit")
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT and not testing:
		_suspend()

func _pad_changed(_id: int, connected: bool) -> void:
	if not connected and pad:
		pad = false
		_suspend()
		tell("手柄已断开，请确认后继续")

func _physics_process(dt: float) -> void:
	if not profile or frozen:
		return
	spectators.excitement = minf(1,ambient.peak)
	banner_left = maxf(0,banner_left-dt)
	if deadline>0:
		deadline -= dt
		if deadline<=0:
			if page=="change":
				choose("next_half")
			elif page=="pitch_result":
				choose("next_ball")
			elif page=="" and quick.state==Drill.READY:
				quick.start()
			return
	if page!="" or not quick or quick.paused:
		return
	if pad and stick.length()>opt.dead*.01:
		var amount := minf(1,(stick.length()-opt.dead*.01)/(1-opt.dead*.01))
		var dir := stick.normalized()*amount
		var dx := dir.x*(.5 if quick.batting else -.5)
		quick.move_cursor(quick.aim+Vector3(dx,-dir.y*.70,0)*(dt/.16)*opt.sensitivity*.01)
	var old := stick
	stick = Vector2.ZERO
	super(dt)
	stick = old
	if quick.path and not delivery:
		delivery = true
		ambient.duck = .35
		if pad and quick.swing.barrel() and opt.vibration>0:
			for device in Input.get_connected_joypads():
				Input.start_joy_vibration(device,.27*opt.vibration*.01,.42*opt.vibration*.01,.075)
		if not quick.batting and not ground_tip and opt.guide and quick.swing.elevation<8:
			ground_tip = true
			tell(key_name("base1",pad)+"   预选传一垒，抢在击跑员前踩垒")
	if quick.state==Drill.REVIEW:
		_finish_pitch()

func _process(dt: float) -> void:
	if not profile or frozen:
		return
	if page in ["","pitch_result","practice_result","lesson_result","change"] and quick:
		super(dt)
	else:
		if page=="finish":
			hero_time += dt
			_final_reaction()
		elif page in ["title","welcome","setup","training","settings","assist","audio","keys","special_keys"] and not quick:
			hero_time += dt
			_portrait()
		elif not quick or not lineup.visible:
			camera.cull_mask = 3
			camera.fov = 39
			camera.position = Vector3(9,16,9)
			camera.look_at(Vector3(-17,1,-23))
		ui.queue_redraw()

func render_age(age: float) -> void:
	visual_time = age
	var state := duel.match_state
	var nums: Array = state.score+[state.teams[0],state.inning,state.side,state.version]
	if board_score!=nums:
		board_score = nums
		for i in 2:
			var parts := PackedStringArray()
			for j in 9:
				var value = state.lines[j][i] if j<state.lines.size() else null
				parts.append("-" if value==null else "×" if value<0 else str(value))
			board_rows[i].text = "%s      %s     %d   %d"%[state.teams[i],"   ".join(parts),state.score[i],quick.ump.book.teams[i].H]
	(lineup as Actors).present_play(duel,age)
	tracking = (duel.path!=null and duel.live.now>=.115) or duel.live.steal_play
	if tracking:
		_broadcast()
		if opt.steady and close_home:
			camera.fov = 45
	else:
		set_view(0 if duel.batting else 1)
		if duel.batting and duel.row.left:
			camera.position.x *= -1
			camera.rotation.y *= -1
		elif not duel.batting and duel.pitcher_row.left:
			camera.position.x = 2
			camera.look_at(Vector3(.21,-.37,0))
	ui.queue_redraw()

func _unhandled_input(ev: InputEvent) -> void:
	if not profile or (frozen and not testing):
		return
	var cmd := ""
	var down := false
	var code := -1
	var joy := ev is InputEventJoypadButton
	if ev is InputEventMouseMotion:
		pad = false
		if page=="":
			_point(ev.position)
		else:
			var index := items().find(ui.action_at(ev.position))
			if index>=0:
				cursor = index
		return
	if ev is InputEventMouseButton and ev.pressed:
		pad = false
		if ev.button_index==MOUSE_BUTTON_LEFT:
			cmd = ui.action_at(ev.position)
			if cmd=="" and page=="":
				_point(ev.position)
				cmd = "press"
			elif cmd!="" and page!="":
				cursor = maxi(0,items().find(cmd))
				choose(cmd)
				get_viewport().set_input_as_handled()
				return
		elif ev.button_index==MOUSE_BUTTON_RIGHT:
			cmd = "cancel" if page!="" or not quick.batting else "power"
			if page=="":
				_point(ev.position)
		elif ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			cmd = "up" if ev.button_index==MOUSE_BUTTON_WHEEL_UP else "down"
	elif ev is InputEventJoypadMotion:
		if page!="":
			return
		if ev.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
			stick[ev.axis] = ev.axis_value
			if stick.length()>.14:
				pad = true
		if ev.axis==JOY_AXIS_TRIGGER_LEFT and trigger!=(ev.axis_value>.45):
			trigger = not trigger
			cmd = "focus" if trigger else "unfocus"
			pad = true
	elif ev is InputEventKey or joy:
		if not joy and ev.echo:
			return
		pad = joy
		code = ev.button_index if joy else ev.keycode
		down = ev.pressed
		if capture!="":
			if not down:
				return
			if not joy and code==KEY_ESCAPE:
				capture = ""
			elif joy==bool(opt.input):
				if profile.bind(capture,code,joy):
					capture = ""
					_save()
				else:
					tell("这个按键已有用途，请换一个")
			return
		if joy:
			cmd = {JOY_BUTTON_A:"enter",JOY_BUTTON_B:"cancel",JOY_BUTTON_START:"pause",
				JOY_BUTTON_DPAD_UP:"up",JOY_BUTTON_DPAD_LEFT:"left",JOY_BUTTON_DPAD_DOWN:"down",
				JOY_BUTTON_DPAD_RIGHT:"right",JOY_BUTTON_LEFT_SHOULDER:"bunt"}.get(code,"")
		else:
			cmd = {KEY_ESCAPE:"pause",KEY_ENTER:"enter",KEY_KP_ENTER:"enter",KEY_UP:"up",KEY_DOWN:"down",
				KEY_LEFT:"left",KEY_RIGHT:"right",KEY_1:"slot0",KEY_2:"slot1",KEY_3:"slot2",
				KEY_F3:"lab",KEY_M:"mute"}.get(code,"")
		if code==profile.code("book",joy):
			cmd = "book"
		if page=="":
			var in_field := (quick.path!=null or quick.live.steal_play) and quick.state==Drill.PLAY
			var map: Dictionary = Profile.PAD if joy else Profile.KEYBOARD
			if joy and in_field and cmd in ["left","up","down","right","bunt"]:
				cmd = ""
			for action in map:
				var field_key: bool = action.begins_with("base") or action in ["all","return","advance"]
				if (field_key==in_field or action=="book") and profile.code(action,joy)==code:
					cmd = action
					break
		if not down:
			if cmd in ["bunt","focus"]:
				cmd = "un"+cmd
			else:
				return
	if cmd!="":
		act(cmd)
		get_viewport().set_input_as_handled()

func act(cmd: String) -> void:
	if cmd=="mute":
		fx.muted = not fx.muted
		tell("效果音已关闭" if fx.muted else "效果音已开启")
		return
	if page!="":
		var options := items()
		if cmd=="lab" and page=="title":
			get_tree().change_scene_to_file.call_deferred("res://live.tscn")
		elif cmd=="pause" and page in ["pitch_result","change","lesson_result","practice_result"]:
			_suspend()
		elif cmd=="book" and page=="history":
			_resume()
		elif cmd=="book" and mode_name=="match" and page in ["pitch_result","change"]:
			pause_from = page
			choose("history")
		elif cmd in ["pause","cancel"]:
			_back()
		elif options.size()>0:
			match cmd:
				"up","down": cursor = posmod(cursor+(1 if cmd=="down" else -1),options.size())
				"left","right":
					if value(options[cursor])!="":
						change(options[cursor],1 if cmd=="right" else -1)
					else:
						cursor = posmod(cursor+(1 if cmd=="right" else -1),options.size())
				"enter": choose(options[cursor])
		ui.queue_redraw()
		return
	if cmd=="pause":
		_suspend()
	elif cmd=="book" and mode_name=="match":
		_suspend()
		choose("history")
	elif cmd=="skip" and mode_name=="lesson":
		choose("skip")
	elif cmd=="unbunt":
		quick.release_bunt()
	elif cmd=="unfocus":
		quick.concentrate(false)
	elif quick.settled>=0:
		if cmd=="enter":
			quick.state = Drill.REVIEW
			_finish_pitch()
	elif quick.path or quick.live.steal_play:
		quick.field_command(cmd)
		_field_input(cmd)
	elif quick.state in [Drill.SELECT,Drill.AIM]:
		if cmd.begins_with("slot"):
			quick.select(int(cmd.right(1)))
		elif cmd=="cancel":
			if quick.state==Drill.AIM:
				quick.cancel()
			else:
				_suspend()
		elif cmd in ["up","down","left","right"]:
			var slot: int = {"left":0,"up":1,"right":2,"down":0}[cmd] if pad else quick.kind+(1 if cmd in ["down","right"] else -1)
			quick.select(slot)
		elif cmd in ["enter","press"]:
			quick.start()
	elif quick.state==Drill.READY:
		if cmd in ["enter","press"]:
			deadline = -1
			quick.start()
	elif cmd in ["press","enter"] and (quick.state!=Drill.PLAY or cmd=="press" or pad):
		quick.press()
	elif cmd=="power":
		quick.attempt(Swing.POWER)
	elif cmd=="bunt":
		quick.attempt(Swing.BUNT)
	elif cmd=="focus":
		quick.concentrate(true)
	elif cmd=="cancel":
		_suspend()
	ui.hits.clear()
	ui.queue_redraw()

func _final_reaction() -> void:
	for card in cards.values():
		card.clear_for_result()
	var state := quick.match_state
	var tied := state.winner<0
	for i in 2:
		var uid: int = state.order[i if tied else state.winner][0 if tied else i+2]
		cards[1-int(uid>10)].salute(uid,2*i-1,hero_time,tied)
	camera.cull_mask = 3
	camera.position = Vector3(1.11,1.21,1.79)
	camera.look_at(Vector3(1.21,.99,-1.7))
	camera.fov = 45

func _portrait() -> void:
	var hero: Actors = cards[1]
	hero.visible = true
	hero.pitcher.visible = true
	hero.box.visible = false
	hero.catcher.visible = false
	for actor in hero.rigs.values():
		actor.visible = false
	hero.session = null
	hero.pose_at(.63+.038*sin(hero_time*1.6))
	hero.ball.visible = true
	camera.cull_mask = 3
	camera.position = Vector3(1.35,1.48,-14.63)
	camera.look_at(Vector3(-1.39,1.26,-17.90))
	camera.fov = 38
