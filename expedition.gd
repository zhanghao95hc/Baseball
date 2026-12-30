## Title and station transitions. A school year is never replaced by a tour.
extends "res://school.gd"
const Tour = preload("res://expedition/run.gd")
const TourSave = preload("res://expedition/save.gd")
const TourFixture = preload("res://expedition/fixture.gd")
const JOURNEY_ACTIONS := {"tour":"随机征程","tour_back":"回标题","tour_book":"征程图鉴","tour_next":"开启新一轮",
	"tour_start":"开始比赛","tour_target":"队员","tour_claim":"确认领取","tour_close":"返回","tour_retry":"重试保存",
	"tour_rival":"对手","tour_past":"历届成绩","tour_exit":"保存回标题"}
var tour: Tour
var tour_file: TourSave
var traveling := false
var tour_seed := 0
var candidate := -1
var award_target := 0
var archive_index := 0
var school_card := 0
var book_from := ""
var save_dest := ""
var preview_captains: Year

func _ready() -> void:
	super()
	if not profile: return
	var folder := save_year.path.get_base_dir()
	var test_path := folder+"/tour-%d.json"%Time.get_ticks_usec() if qa else ""
	tour_file = TourSave.new(test_path)

func active_team() -> Year:
	return tour if traveling and tour else year

func _title() -> void:
	traveling = false
	tour = null
	preview_captains = null
	super()

func _menu(which: String, at := 0) -> void:
	super(which,at)
	if which.begins_with("tour_"):
		for card in cards.values(): card.visible = false
		tracking = false
		banner_left = 0

func _checkpoint() -> void:
	if not traveling: super()

func _tour_open() -> void:
	tour = tour_file.restore()
	if tour_file.protected:
		tell(tour_file.warning)
		return
	traveling = true
	candidate = -1
	if not tour: _captains()
	else: _tour_route()
	if tour_file.warning!="": tell(tour_file.warning)

func _captains() -> void:
	preview_captains = Year.new()
	preview_captains.populate(1)
	_menu("tour_captains")

func _tour_route() -> void:
	candidate = -1
	match tour.d.phase:
		"ready": _menu("tour_ready")
		"reward": _menu("tour_reward")
		"finished": _menu("tour_result")

# Failed writes leave the current transaction in memory. A retry writes it
# directly without running settlement, distribution or a team draft again.
func _save_tour(dest := "route") -> void:
	save_dest = dest
	if not tour_file.store(tour):
		_menu("tour_error")
		return
	match dest:
		"title": _title()
		"play": _begin_fixture(TourFixture.new(cards[0].release_point,Players.RELEASE))
		"settled":
			if page=="tour_error":
				_release_game()
				_tour_route()
		_: _tour_route()

func _accept() -> void:
	if not traveling:
		super()
		return
	if tour.d.phase!="ready": return
	if not tour.settle(fixture.receipt()):
		tell("战报未通过核对，请从赛前重试")
		return
	_save_tour("settled")

func _after_pitch() -> void:
	if not traveling or not fixture.match_state.finished:
		super()
		return
	_accept()
	_release_game()
	if page=="tour_error":
		save_dest = "route"
		return
	_tour_route()

func _release_game() -> void:
	fixture = null
	quick = null
	match_game = null
	duel = null
	session = null
	need_sub = false

func _close_line(apply: bool) -> void:
	if not traveling or fixture:
		super(apply)
		return
	if apply:
		if _warn(tour.valid_line(draft,positions,tour.eligible())): return
		if tour.lock_line(draft,positions): _save_tour()
	else: _menu("tour_ready")

func items() -> Array:
	match page:
		"tour_captains": return ["captain_19","captain_14","captain_11","tour_back"]
		"tour_ready":
			var ids := []
			if tour.choices().size()>1: ids.append_array(["route_0","route_1"])
			return ids+["tour_start","scheme","focused","arrange","tour_book","tour_exit"]
		"tour_reward":
			var ids := ["prize_0","prize_1","prize_2"]
			if candidate>=0:
				if tour.d.offers[candidate]!="video": ids.append("tour_target")
				ids.append("tour_claim")
			return ids+["tour_exit"]
		"tour_result": return ["tour_next","tour_book","tour_back"]
		"tour_book": return ["tour_rival","tour_past","tour_close"] if tour.history.size() else ["tour_rival","tour_close"]
		"tour_error": return ["tour_retry"]
	return super()

func label(id: String) -> String:
	if id in JOURNEY_ACTIONS: return JOURNEY_ACTIONS[id]
	return super(id)

func value(id: String) -> String:
	match id:
		"tour_target": return tour.player(award_target).name
		"tour_rival": return Year.SCHOOLS[school_card]
		"tour_past": return "%d / %d"%[archive_index+1,tour.history.size()]
	return super(id)

func change(id: String, by: int) -> void:
	if not page.begins_with("tour_"):
		super(id,by)
		return
	match id:
		"tour_target": award_target = _cycle(tour.targets(tour.d.offers[candidate]),award_target,by)
		"tour_past": archive_index = posmod(archive_index+by,tour.history.size())
		"tour_rival": school_card = posmod(school_card+by,Year.SCHOOLS.size())
		"scheme": tour.d.mode = posmod(tour.d.mode+by,3)
		"focused": tour.d.focus_id = _cycle(tour.d.members,tour.d.focus_id,by)
	ui.queue_redraw()

func choose(id: String) -> void:
	if page=="title" and id=="tour":
		opt.last = STORED_TITLES.find(id)
		_save()
		_tour_open()
		return
	if not page.begins_with("tour_") or id=="exit":
		super(id)
		return
	if id not in items(): return
	if id.begins_with("captain_"):
		var run := Tour.new()
		var seed_value := tour_seed if tour_seed else int(Time.get_unix_time_from_system())+Time.get_ticks_usec()%1000000
		run.assemble(seed_value,int(id.get_slice("_",1)),tour.history if tour else [])
		tour = run
		_save_tour()
	elif id.begins_with("route_"):
		tour.d.pick = int(id.get_slice("_",1))
		tour.d.serial+=1
		_save_tour()
		if page=="tour_ready": cursor = items().find("tour_start")
	elif id.begins_with("prize_"):
		candidate = int(id.get_slice("_",1))
		award_target = tour.targets(tour.d.offers[candidate]).front()
		_menu(page,3)
	else:
		match id:
			"tour_start": _save_tour("play")
			"tour_target","tour_past","tour_rival","scheme","focused": change(id,1)
			"tour_claim":
				if tour.claim(tour.d.turn,tour.d.offers[candidate],award_target): _save_tour()
			"arrange": _edit()
			"tour_next": _captains()
			"tour_back","tour_exit","tour_close": _back()
			"tour_retry": _save_tour(save_dest)
			"tour_book":
				school_card = tour.rival()
				archive_index = maxi(tour.history.size()-1,0)
				book_from = page
				_menu("tour_book")
	ui.queue_redraw()

func _back() -> void:
	match page:
		"tour_book": _menu(book_from)
		"tour_error": tell("保存尚未完成，请重试")
		"tour_reward","tour_ready": _save_tour("title")
		"tour_result": _title()
		"tour_captains":
			if tour: _menu("tour_result")
			else: _title()
		_: super()
