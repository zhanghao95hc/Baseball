## P5 flow and controls. Simulation and save data have separate owners.
extends "res://game.gd"
const Cases = Match.Situations
const Records = preload("res://simulation/results.gd")
const LIGHTS := ["晴天下午","黄昏","夜场","阴天"]
const RATES := [.25,.5,1.]
const LABEL := {"challenges":"逆转挑战","derby":"全垒打大赛","features":"比赛规则","light":"球场光照",
	"replays":"精彩球自动回放","retry":"原题再来","shuffle":"换一种配球","pick":"返回选题",
	"watch":"回放","derby_start":"开始十球","board":"本地排名","division":"成绩分组","another_ten":"再打十球",
	"rate":"速度","release":"出手","contact":"接触","touch":"触垒前","return_clip":"返回",
	"analyze":"打击复盘","other_side":"切换球队","prev_pa":"上一打席","next_pa":"下一打席",
	"review_call":"查看判定","skip_cut":"继续","step_ball":"下一球"}
var records: Records
var chapter := 0
var source := 0
var division := 0
var derby_rank := 0
var recorded_result := false
var cut_key := ""
var cut_time := 0.
var tape: Match.Tape
var ghost: Duel
var clip_from := ""
var clip_cursor := 0
var clip_left := -1.
var playhead := 0.
var playing := false
var rate_index := 2
var auto_clip := false
var auto_mark := {}
var dragging := false
var clip_start := 0.
var clip_end := 0.
var clip_team := 0
var stick_scrub := 0.

func _ready() -> void:
	super()
	if not profile: return
	var test_path := profile.path.get_base_dir()+"/"
	if qa:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(test_path))
	records = Records.new(test_path+"showcase-%d.json"%Time.get_ticks_usec() if qa else "")
	if records.warning!="": tell(records.warning)
	park.set_light(0)

func items() -> Array:
	match page:
		"traits": return ["back"]
		"challenges": return ["stage0","stage1","stage2","stage3","stage4","back"]
		"stage_end":
			var choices := ["retry","review_call","watch"]
			if records.cleared(chapter): choices.append("shuffle")
			return choices+["pick","title"]
		"derby": return ["derby_start","division","board","back"]
		"board": return ["division","back"]
		"derby_ball": return ["step_ball"]
		"derby_end": return ["another_ten","board","title"]
		"cut": return ["skip_cut"]
		"replay": return ["toggle","rate","release","contact","touch","return_clip"]
		"history":
			return ["older","newer","watch","guide","back"] if quick and quick.recorded.size() else ["back"]
		"details": return ["rehearse","watch","back"]
		"box": return ["point","analyze","again","reverse","rehearse","watch","title"]
		"bat_review": return REVIEW_ACTIONS
		"pause":
			if mode_name=="derby": return ["resume","settings","restart","quit"]
			if quick and quick.chapter>=0: return ["resume","settings","history","restart","quit"]
	return super()

func label(id: String) -> String:
	if page=="special_keys": return super(id)
	if id.begins_with("stage"): return Cases.TITLES[int(id.right(1))]
	if id=="toggle": return "暂停" if playing else "播放"
	if id=="quit" and quick and quick.chapter>=0: return "返回选题"
	if id=="restart" and quick and quick.chapter>=0: return "重试本题"
	if id=="restart" and mode_name=="derby": return "重开十球"
	if id in LABEL: return LABEL[id]
	return super(id)

func value(id: String) -> String:
	match id:
		"features": return "特色" if opt.features else "标准"
		"light": return LIGHTS[opt.light]
		"division": return "辅助" if division else "标准"
		"rate": return str(RATES[rate_index])+" ×"
	return super(id)

func change(id: String, by: int) -> void:
	match id:
		"division": division = 1-division
		"light":
			opt.light = posmod(opt.light+by,4)
			_save()
		"rate": rate_index = posmod(rate_index+by,3)
		_: super(id,by)
	if page=="setup" or page=="card":
		park.set_light(opt.light)
	if mode_name=="derby" and quick: _lock_division()

func _lock_division() -> void:
	quick.assist = bool(division)
	quick.horizontal = bool(division)
	quick.allow_focus = bool(division)
	quick.predict = bool(division)

func _title() -> void:
	pause_from = ""
	tape = null
	ghost = null
	park.set_light(0)
	super()

func _menu(which: String, at := 0) -> void:
	super(which,at)
	if which in ["derby","challenges","board","stage_end","derby_end"]:
		for card in cards.values(): card.visible = false
		tracking = false
	if which=="setup" or which=="card": park.set_light(opt.light)
	if which in ["training","title","derby"]: park.set_light(0)

func _new_match() -> void:
	auto_mark.clear()
	park.set_light(opt.light)
	super()

func _new_challenge(index: int, seed_value := 0) -> void:
	chapter = index
	mode_name = "match"
	final_page = {}
	recorded_result = false
	ground_tip = false
	auto_mark.clear()
	quick = Match.new(cards[0].release_point,Players.RELEASE)
	quick.challenge(index,opt,seed_value)
	match_game = quick
	source = quick.master_seed
	park.set_light(Cases.WEATHER[index])
	_enter_pitch()

func _new_derby() -> void:
	mode_name = "derby"
	recorded_result = false
	match_game = null
	var params := opt.duplicate(true)
	params.easy = bool(division)
	params.auto = true
	quick = Match.new(cards[0].release_point,Players.RELEASE)
	quick.start_derby(params,replay_seed)
	park.set_light(0)
	_enter_pitch()

func _enter_pitch() -> void:
	super()
	if mode_name=="derby": _lock_division()
	if quick.ai_cut!="":
		_cut(quick.ai_cut)

func _cut(which: String) -> void:
	cut_key = which
	cut_time = 0.
	_menu("cut")

func _activate(which: String) -> void:
	if quick.awaken(quick.player_side,which):
		_cut(which)

func choose(id: String) -> void:
	if page=="box" and id=="analyze":
		if not bat_review:
			bat_review = BatReview.new(quick.ump.book,quick.recorded,quick.player_side)
		_menu("bat_review",REVIEW_ACTIONS.find("newer"))
		return
	if page=="bat_review" and id not in ["rehearse","watch","back"]:
		if id=="other_side":
			bat_review.side = 1-bat_review.side
		elif id.begins_with("pitch_row_"):
			bat_review.selection[bat_review.side] = int(id.trim_prefix("pitch_row_"))
			cursor = REVIEW_ACTIONS.find("newer")
		elif id in ["older","newer","prev_pa","next_pa"]:
			bat_review.move(-1 if id in ["older","prev_pa"] else 1,id in ["prev_pa","next_pa"])
		ui.queue_redraw()
		return
	if page=="special_keys" and LABELS.has(id):
		change(id,1)
		return
	if id.begins_with("stage"):
		_new_challenge(int(id.right(1)))
		return
	if id.begins_with("skill_"):
		_activate(id.trim_prefix("skill_"))
		return
	if page=="title" and id in ["challenges","derby"]:
		opt.last = STORED_TITLES.find(id)
		_save()
		_menu(id)
		return
	match id:
		"division","rate": change(id,1)
		"skip_cut": _menu("")
		"retry": _new_challenge(chapter,source)
		"shuffle":
			if records.cleared(chapter): _new_challenge(chapter,int(Time.get_ticks_usec()))
		"pick":
			_title()
			_menu("challenges",chapter)
		"derby_start","another_ten": _new_derby()
		"board": _menu("board")
		"step_ball":
			var rethrow := quick.invalid_delivery
			if quick.distances.size()==10:
				if not recorded_result:
					recorded_result = true
					var entry := quick.score_row()
					derby_rank = records.rank(entry,division)
					if not records.record_derby(entry,division): tell("本轮成绩未能写入本机")
				_menu("derby_end")
			else:
				quick.next_machine_ball()
				_enter_pitch()
				if rethrow: quick.start()
		"yes":
			if pending=="restart" and quick and quick.chapter>=0: _new_challenge(chapter,source)
			elif pending=="quit" and quick and quick.chapter>=0: choose("pick")
			elif pending=="restart" and mode_name=="derby": _new_derby()
			else: super(id)
		"watch": watch()
		"toggle":
			auto_clip = false
			if playhead>=clip_end: playhead = clip_start
			playing = not playing
		"release","contact","touch":
			var point: float = {"release":0.,"contact":tape.action_time,"touch":tape.finish_time}[id]
			auto_clip = false
			clip_start = tape.start
			clip_end = tape.end
			playhead = clampf(point-.25,clip_start,clip_end)
			playing = true
		"return_clip": _exit_clip()
		"review_call":
			pause_from = "stage_end"
			review_index = quick.recorded.size()-1
			_menu("history")
		"next_ball":
			if quick.chapter>=0 and not quick.result.is_empty():
				_menu("stage_end")
			else:
				super(id)
				if page=="cut" or quick.chapter>=0: deadline = -1.
		"back": _back()
		_: super(id)

func _back() -> void:
	match page:
		"bat_review": _menu("box",1)
		"traits": _menu("")
		"cut": _menu("")
		"replay": _exit_clip()
		"stage_end": choose("pick")
		"derby_ball": _suspend()
		"board","derby_end":
			_title()
			_menu("derby")
		"history":
			if quick.chapter>=0 and quick.result.size() and recorded_result and pause_from=="stage_end":
				_menu("stage_end")
			else: super()
		_: super()

func _finish_pitch() -> void:
	if mode_name=="derby":
		render_age(quick.t)
		if not quick.invalid_delivery: ambient.call_play(quick.ruling)
		_menu("derby_ball")
		deadline = .85 if quick.invalid_delivery else -1.
		return
	super()
	if quick.exercise or quick.ruling.get("status")!="committed": return
	if quick.chapter>=0:
		deadline = -1.
		if quick.result.size() and not recorded_result:
			recorded_result = true
			if not records.record_challenge(quick.result,quick.branch_log): tell("本题成绩未能写入本机")
	var r := quick.ruling
	var half := "%d-%d"%[r.before.inning,r.before.side]
	if opt.replays and quick.tape and quick.tape.highlight!="" and (r.finished or not auto_mark.has(half)):
		auto_mark[half] = true
		watch(true)

func _resume() -> void:
	super()
	if page=="derby_ball" and quick.invalid_delivery: deadline = .85

func _suspend() -> void:
	if page=="derby_ball":
		pause_from = page
		_menu("pause")
	elif page=="replay":
		playing = false
		dragging = false
	elif page=="cut":
		pause_from = page
		_menu("pause")
	else: super()

func watch(automatic := false) -> void:
	if not quick or quick.recorded.is_empty() or page=="replay": return
	var moment: Dictionary = quick.recorded.back()
	if page=="bat_review": moment = quick.recorded[bat_review.current().entry.pitch-1]
	elif page=="history": moment = quick.recorded[review_index]
	elif page in ["box","details","club_report"]: moment = final_page.sample
	if not moment.has("tape"): return
	_play_tape(moment.tape,automatic)

func _play_tape(recording: Match.Tape, automatic := false) -> void:
	tape = recording
	ghost = tape.viewer()
	clip_from = page
	clip_left = deadline
	clip_cursor = cursor
	clip_team = tape.pitcher.get("school",int(not tape.pitcher.left))
	rate_index = 2
	clip_start = tape.start
	clip_end = tape.end
	auto_clip = automatic
	if automatic and tape.highlight=="极限接杀":
		rate_index = 1
		clip_start = maxf(tape.start,tape.caught_at-1.3)
		clip_end = minf(tape.end,tape.caught_at+.99)
	elif automatic:
		clip_start = maxf(tape.start,tape.end-4.5)
		if clip_end-clip_start<3.:
			rate_index = 1
			clip_start = maxf(tape.start,tape.end-2.5)
			clip_end = maxf(tape.end,clip_start+1.6)
	playhead = clip_start
	playing = true
	dragging = false
	stick_scrub = 0.
	_menu("replay")
	for team in cards: cards[team].visible = team==clip_team
	_paint_replay()

func _paint_replay() -> void:
	tape.seek(ghost,playhead)
	(cards[clip_team] as Actors).present_play(ghost,ghost.t)
	if (ghost.path and ghost.live.now>=.115) or ghost.live.steal_play:
		_broadcast(ghost)
		var field := ghost.live.field
		var since := ghost.live.now-field.pressed_at
		if field.landed and field.acrobat and since>=-.06 and since<=.79:
			var p: Vector3 = field.men[field.acrobat].pos
			var target := p+Vector3.UP*(1.19 if field.jumping else 1.04)
			target += (ghost.live.ball-target).limit_length(1.49)*.47
			camera.position = target+Vector3(6.3,1.45,2.5)
			camera.look_at(target)
			camera.fov = 39.
	else:
		set_view(0)
		if ghost.row.left:
			camera.position.x *= -1.
			camera.rotation.y *= -1.
	ui.queue_redraw()

func _exit_clip() -> void:
	playing = false
	dragging = false
	ghost = null
	tape = null
	_menu(clip_from,clip_cursor)
	deadline = clip_left
	if page in ["pitch_result","history"]:
		for team in cards: cards[team].visible = cards[team]==lineup
		render_age(quick.t)

func _scrub(at: float) -> void:
	auto_clip = false
	playing = false
	playhead = clampf(at,clip_start,clip_end)
	_paint_replay()

func _close_up() -> void:
	# Frame the actual school, handedness and actor, before time starts.
	var lead := lineup as Actors
	var point := lead.pitcher.body.global_position+Vector3.UP*.28
	var eye := Vector3(.83,.04,2.31)
	if cut_key in ["hero","summer"]:
		point = lead.hitter.body.global_position+Vector3.UP*.28
		eye = Vector3(-1.04 if quick.row.left else 1.04,.04,-1.95)
	elif cut_key=="guard":
		point = lead.rigs[11].body.global_position+Vector3.UP*.28
		eye = Vector3(.91,.05,2.25)
	camera.cull_mask = 3
	camera.fov = 36.-3.*smoothstep(0,1.05,cut_time)
	camera.position = point+eye
	camera.look_at(point-Vector3.UP.cross(eye)*.32)
	ui.queue_redraw()

func _physics_process(dt: float) -> void:
	if not profile or frozen: return
	if page=="cut":
		cut_time += dt
		if cut_time>=1.05: _menu("")
		return
	if page=="replay":
		if absf(stick_scrub)>.19:
			_scrub(playhead+stick_scrub*dt*2.5)
		elif playing:
			playhead = minf(clip_end,playhead+dt*RATES[rate_index])
			if playhead>=clip_end:
				playing = false
				if auto_clip: _exit_clip()
		return
	if page=="derby_ball" and deadline>0:
		deadline -= dt
		if deadline<=0: choose("step_ball")
		return
	super(dt)

func _process(dt: float) -> void:
	if page=="replay" and not frozen: _paint_replay()
	elif page=="cut": _close_up()
	else: super(dt)

func _unhandled_input(ev: InputEvent) -> void:
	if not profile or (frozen and not testing): return
	if page=="replay":
		if ev is InputEventJoypadMotion and ev.axis==JOY_AXIS_LEFT_X:
			stick_scrub = ev.axis_value
			return
		if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
			dragging = ev.pressed and ui.scrub.has_point(ev.position)
		if dragging and (ev is InputEventMouseButton or ev is InputEventMouseMotion):
			_scrub(lerpf(clip_start,clip_end,(ev.position.x-ui.scrub.position.x)/ui.scrub.size.x))
			return
	var joy := ev is InputEventJoypadButton
	if (joy or (ev is InputEventKey and not ev.echo)) and ev.pressed and capture=="":
		var code: int = ev.button_index if joy else ev.keycode
		if page in ["pitch_result","history","box","details","bat_review","stage_end"] and code==profile.code("watch",joy):
			pad = joy
			watch()
			return
		if page=="" and quick.features:
			pad = joy
			if code==profile.code("steal",joy) and quick.batting and quick.can_steal():
				act("steal")
				return
			if code==profile.code("jump",joy) and not quick.batting and quick.path:
				act("jump")
				return
			if code==profile.code("traits",joy) and quick.ready():
				pad = joy
				_menu("traits")
				return
			if code in [profile.code("awake",joy),profile.code("alternate",joy)] and quick.ready():
				var list := quick.talents.options(quick.match_state,quick.player_side)
				var index := int(code==profile.code("alternate",joy))
				if list.size()>index:
					_activate(list[index])
					return
	super(ev)

func act(cmd: String) -> void:
	if page=="bat_review" and cmd in ["left","right"]:
		bat_review.move(-1 if cmd=="left" else 1)
		ui.queue_redraw()
		return
	if page=="" and quick.batting and (quick.live.steal_play or quick.derby) and (cmd.begins_with("base") or cmd in ["all","return","advance"]):
		return
	if page=="replay" and cmd in ["left","right"]:
		_scrub(playhead+(.25 if cmd=="right" else -.25))
	elif page=="history" and cmd=="book" and pause_from=="stage_end":
		_menu("stage_end")
	elif page=="" and cmd=="traits" and quick.ready():
		_menu("traits")
	elif page=="" and cmd=="steal":
		quick.toggle_steal()
	elif page=="" and cmd=="jump":
		quick.stretch()
	elif page=="" and cmd.begins_with("skill_"):
		choose(cmd)
	else:
		super(cmd)
