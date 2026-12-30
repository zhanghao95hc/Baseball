## H5, opt-in only. Count real time between samples, never advance the match.
## Write anonymous local totals at the final score, never keys or player names.
extends Node
const Review = preload("res://simulation/batting_review.gd")
const Match = preload("res://simulation/showcase.gd")
var game
var folder := ""
var first_decision_ms := -1
var active_id := 0
var last_ms := 0
var bucket := ""
var duration := {}
var written := false
var total := 0
var latest := {}

func attach(root, directory: String) -> void:
	game = root
	folder = directory
	set_physics_process(not game.testing)

func _physics_process(_dt: float) -> void:
	sample(Time.get_ticks_msec())

func _bucket(q: Match) -> String:
	if game.frozen or game.page in ["pause","confirm","settings","keys","special_keys","assist","audio"]:
		return "paused"
	if game.page=="replay": return "replay"
	if game.page=="change": return "change"
	if game.page=="history": return "book"
	if game.page=="pitch_result" or q.settled>=0: return "call"
	if game.page!="": return "other"
	if q.state==Match.PLAY: return "live" if q.t>=0 else "windup"
	return "prepare"

func sample(now: int) -> void:
	var current: Match = game.quick
	if first_decision_ms<0 and current and current.batting and not game.fixture and current.chapter<0 and not current.derby:
		if game.mode_name in ["work","match","lesson"] and (game.mode_name!="lesson" or game.lesson!=0):
			if current.swing.mode!=Match.Swing.TAKE or current.resolved:
				first_decision_ms = now
	var q: Match = game.match_game
	if not q or game.fixture or q.chapter>=0:
		active_id = 0
		return
	if active_id!=q.get_instance_id():
		active_id = q.get_instance_id()
		last_ms = now
		bucket = _bucket(q)
		duration = {"prepare":0,"windup":0,"live":0,"call":0,"change":0,"replay":0,"book":0,"paused":0,"other":0}
		written = false
	if written: return
	duration[bucket] += now-last_ms
	last_ms = now
	bucket = _bucket(q)
	if not q.match_state.finished or game.page not in ["finish","box"]: return
	written = true
	total += 1
	var elapsed := 0
	for ms in duration.values(): elapsed += int(ms)
	var review := Review.new(q.ump.book,q.recorded,q.player_side)
	var player: Dictionary = review.summary[q.player_side]
	var fouls := 0
	for row in review.rows[q.player_side]:
		fouls += int(row.entry.call=="foul")
	latest = {"source":"automation" if game.testing else "local_trial","game":total,
		"engine":Engine.get_version_info().string,"first_decision_ms":first_decision_ms,
		"elapsed_ms":elapsed,"active_ms":elapsed-duration.paused,"time_ms":duration.duplicate(),
		"features":q.features,"easy":q.settings_at_start.easy,"strong":q.settings_at_start.strong,
		"player_side":q.player_side,"score":q.match_state.score.duplicate(),"pitches":q.recorded.size(),
		"pa":review.summary[0].pa+review.summary[1].pa,"player_pitches":review.rows[q.player_side].size(),
		"player_pa":player.pa,"player_fouls":fouls,"outside":player.outside,"chase":player.chase}
	var file := FileAccess.open(folder+"/quick-%02d.json"%total,FileAccess.WRITE)
	if not file:
		game.tell("本次试玩统计未能保存")
		return
	file.store_line(JSON.stringify(latest))
	file.close()
