## One C1 transaction. Rebuild the provisional result from a sorted event prefix.
## Neither a camera nor the animation clock can finalize a disputed play.
extends RefCounted
const Ball = preload("res://rules/ball.gd")
const Runners = preload("res://rules/runners.gd")
var before: Dictionary
var pitch: Dictionary
var action: String
var used_focus := false
var runners: Runners
var ball := Ball.new()
var balls: int
var strikes: int
var completed := false
var done := false
var stuck := false
var contact := false
var call := ""
var reason := ""
var owner := 0
var last_action := 0.0
var first_option := -1.0
var watch_steal := false
var observed := false
var over_plate := Vector3.ZERO
var popup_called := false
var invalid := ""
var last_time := 0.0

func _init(snapshot: Dictionary, packet: Dictionary) -> void:
	before = snapshot
	pitch = packet
	action = packet.action
	used_focus = packet.get("focus",false)
	runners = Runners.new(before)
	balls = before.balls
	strikes = before.strikes

func _pitch_count(outcome: String, t: float) -> void:
	reason = outcome
	call = outcome
	if outcome=="ball":
		balls += 1
		if balls==4:
			call = "walk"
			runners.award(call,t)
			completed = true
	elif outcome!="foul" or strikes<2 or action=="bunt":
		strikes += 1
		if strikes==3:
			call = "strikeout"
			runners.start_batter()
			runners.retire(before.batter,"strikeout",t)
			completed = true
			if outcome=="foul":
				reason = "bunt_foul"
	elif outcome=="foul":
		reason = "still_two"
	watch_steal = pitch.steal and outcome!="foul" and call!="walk" and not _third()
	done = not watch_steal

func _third() -> bool:
	return before.outs+runners.outs.size()>=3

func _field(e: Dictionary) -> void:
	var was_fair := ball.fair
	var was_caught := ball.caught
	if e.type=="control":
		owner = e.actor
	if not contact or was_caught:
		return
	ball.observe(e)
	if ball.decision=="foul":
		runners = Runners.new(before)
		_pitch_count("foul",e.time)
		return
	if ball.decision in ["home_run","ground_double"]:
		call = ball.decision
		reason = call
		runners.award(call,e.time)
		completed = true
		done = true
		return
	if ball.caught:
		runners.catch_ball(ball.touched_at,e.time)
		call = "catch"
		reason = "caught_fair" if ball.fair else "caught_foul"
		completed = true
	elif ball.fair and not was_fair:
		call = "fair"
		reason = "in_play"
		completed = true
		if ball.popup:
			popup_called = true
			runners.retire(before.batter,"popup",e.time)
			call = "infield_fly"
			reason = call
		else:
			runners.force_chain()

func _defense(e: Dictionary) -> void:
	if owner==0 or e.actor!=owner:
		runners.notes.append({"time":e.time,"kind":"no_control","id":e.actor})
		return
	if e.type=="throw":
		if e.target>1 and e.data.has("first_eta") and runners.first_time<0:
			first_option = e.data.first_eta
		owner = 0
	elif e.type=="step":
		runners.step(e.target,e.time)
	else:
		runners.tag(e.target,e.time)

func _check(e: Dictionary) -> void:
	var quiet: float = e.time-last_action
	if e.data.get("paused",false) or not observed:
		return
	if contact and not ball.fair and not ball.caught and not ball.grounded:
		return
	if owner!=0 and runners.settled() and (completed or watch_steal) and not e.data.get("pending",false):
		done = quiet+.00000001>=.6
	elif quiet>=5 and (ball.grounded or owner!=0 or watch_steal or ball.caught or ball.wall_hit):
		stuck = true

func _event(e: Dictionary) -> void:
	if e.type=="check":
		_check(e)
		return
	if e.type=="swing":
		if observed or action!="take" or e.actor!=before.batter or e.data.get("action") not in ["normal","power","bunt"]:
			invalid = "illegal_swing"
			return
		action = e.data.action
		return
	if e.type=="focus":
		if observed or used_focus or e.actor!=before.batter or before.focus[before.side]<=0:
			invalid = "illegal_focus"
			return
		used_focus = true
		return
	if e.type in ["contact","plate"]:
		if observed or (e.type=="contact" and action=="take"):
			invalid = "conflicting_pitch"
			return
		observed = true
		over_plate = e.pos
		if e.type=="plate":
			_pitch_count(Ball.pitch_call(e.pos,action!="take",e.data.get("bounced",false)),e.time)
		else:
			contact = true
			ball.contact(before,action=="bunt",e.data)
			runners.start_batter()
			# C4: with two outs runners may go on contact. Reserve the
			# forced destinations even if a long fly is still in the air.
			# A foul restores the snapshot and a catch ends the half.
			if before.outs==2:
				runners.force_chain()
	elif e.type=="leave":
		runners.leave(e.actor,e.time)
	elif not observed and e.type!="motion":
		invalid = "missing_contact_or_plate"
	elif e.type=="arrive":
		runners.arrive(e.actor,e.target,e.time)
	elif e.type in ["step","tag","throw"]:
		_defense(e)
	elif e.type!="motion":
		_field(e)
	last_action = e.time
	if _third():
		done = true

func evaluate(events: Array) -> Dictionary:
	for e in events:
		if done or stuck or not invalid.is_empty():
			break
		last_time = e.time
		_event(e)
	if not invalid.is_empty():
		return {"status":"invalid","reason":invalid}
	var result := {"status":"retry" if stuck else "live","call":call,"reason":reason,
		"action":action,"used_focus":used_focus,"completed":completed,"balls":0 if completed else balls,"strikes":0 if completed else strikes,
		"bases":runners.bases(),"pending":runners.pending.duplicate(true),"outs":runners.outs.duplicate(true),
		"notes":runners.notes.duplicate(true),"scorers":[],"fair":ball.fair,"caught":ball.caught,
		"popup":ball.popup,"popup_possible":ball.possible_popup and not completed and not done,
		"plate_point":over_plate,"last_time":last_time,"owner":owner}
	if not done:
		return result
	result.status = "ready"
	_score(result)
	return result

func _score(result: Dictionary) -> void:
	var scorers := []
	var cutoff := INF
	if _third():
		var third: Dictionary = runners.outs[-1]
		if third.kind in ["force","before_first","catch","popup","strikeout"]:
			cutoff = -1.0
		else:
			cutoff = third.time
		if not runners.pending.is_empty():
			result.reason = third.kind
	for run in runners.pending:
		if run.time<cutoff:
			scorers.append(run.id)
	var final_bottom: bool = before.inning>=before.innings and before.side==1
	var needed: int = before.score[0]-before.score[1]+1
	result.walkoff = final_bottom and needed>0 and scorers.size()>=needed
	if result.walkoff and call!="home_run":
		scorers.resize(needed)
	result.scorers = scorers
	result.double_play = runners.outs.size()>=2
	result.sac_bunt = (action=="bunt" and call=="fair" and before.outs<2
		and runners.outs.size()==1 and runners.outs[0].id==before.batter and runners.advanced)
	result.sac_fly = ball.caught and not scorers.is_empty()
	result.choice = first_option>=0 and first_option<runners.first_time
	result.hit = runners.first_time>=0 and call in ["fair","home_run","ground_double"] and not result.choice and not result.sac_bunt
	result.rbi = scorers.size() if not result.double_play and (contact or call=="walk") else 0
