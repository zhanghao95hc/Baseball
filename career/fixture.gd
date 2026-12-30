## A career game runs the same Duel, LivePlay, scorebook and umpire as P5.
## The calendar receives a detached receipt only after the last out / walkoff.
extends "res://simulation/showcase.gd"
const Clips = preload("res://career/clip_store.gd")
const Year = preload("res://career/year.gd")
const Facts = preload("res://career/story_facts.gd")
var scenes := Facts.new()
var _pinch_entered := false
var visitors := {}
var signal_text := ""
const STEP := 1.0/120
var season: Year
var eligible := []
var roles := []
var unavailable := []
var appearances := {}
var rest := {}
var next_defense := []
var scheme := 0
var human := true
var reason := ""
var reserved := false
var pending_mode := -1
var watch_id := 0
var substitutions := []
var new_plate := true

func open(year: Year, options: Dictionary) -> void:
	season = year
	var d := year.d
	eligible = year.eligible().duplicate()
	roles = d.roles.duplicate()
	scheme = d.mode
	watch_id = d.focus_id
	var settings := options.duplicate(true)
	settings.features = true
	talents.unlocked = year.unlocked()
	setup(1,1,settings,d.seed+541*d.turn)
	decide()

func _format_game() -> State:
	var formal := season.official(season.d.turn)
	return State.new(season.season_id(),9 if formal else 3,formal)

func _initial_energy(uid: int) -> float:
	return Year.stamina(season.player(uid))

func _new_state() -> void:
	var d := season.d
	match_state = _format_game()
	var s := match_state
	Roster.assign(s)
	visitors = season.scout_report(d.turn)
	s.teams[0] = visitors.name
	s.order[0] = visitors.order.duplicate()
	for visitor in visitors.rows:
		s.players[visitor.id] = visitor.duplicate(true)
	s.stamina[0] = 70.+.6*s.players[6].endurance
	brains[1].conserve = visitors.conserve
	# Replace the entire home side so retired players cannot leak into the game.
	for uid in s.order[1]: s.players.erase(uid)
	s.order[1] = d.order.duplicate()
	for uid in eligible:
		var base := season.player(uid)
		s.players[uid] = Year.effective(base,base.main)
		rest[uid] = _initial_energy(uid)
	_update_positions()
	ump = Referee.new(s)
	features = true
	talents.enabled = true
	assert(s.validation_error()=="")

func _update_positions() -> void:
	var s := match_state
	for i in 9:
		var uid: int = s.order[1][i]
		s.players[uid] = Year.effective(season.player(uid),roles[i])
		if roles[i]=="P": s.stamina[1] = rest[uid]

func ready_pitch() -> void:
	if match_state.side==0 and not next_defense.is_empty():
		_replace(next_defense,roles)
		next_defense = []
	kind = 0
	super()
	for men in [live.field.men,live.runners.men]:
		for uid in men: men[uid].number = match_state.players[uid].number
	pitcher_row = pitcher_row.duplicate()
	pitcher_row.left = pitcher_row.get("throw_left",pitcher_row.left)
	origin.x = absf(origin.x)*(1 if pitcher_row.left else -1)
	repertoire = pitcher_row.get("pitches",SLOTS if pitcher_row.left else LIN)
	# The pre-release display must be fitted from the same hand as the pitch.
	pitch.fixed(origin,repertoire[0])

func select(slot: int) -> void:
	if slot>=repertoire.size(): slot = 0
	super(posmod(slot,repertoire.size()))

func key_reason() -> String:
	var s := match_state
	if s.side==1 and s.inning>=s.innings and s.score[0]-s.score[1]<=1+3-s.bases.count(0): return "再见机会"
	if s.inning>=7 and absi(s.score[0]-s.score[1])<=2: return "七局后分差不超过两分"
	if s.bases[1] or s.bases[2]: return "得点圈有人"
	if (s.side==1 and s.batter()==watch_id) or (s.side==0 and s.fielder("P")==watch_id):
		return "指定球员  ·  "+s.players[watch_id].name
	return ""

func decide() -> void:
	signal_text = ""
	if not new_plate: return
	if pending_mode>=0:
		scheme = pending_mode
		pending_mode = -1
	reason = "已预约接管" if reserved else key_reason() if scheme==1 else ""
	human = scheme==0 or reserved or reason!=""
	reserved = false
	_story_signal()

func _story_signal() -> void:
	signal_text = ""
	var s := match_state
	if s.side==0 and s.fielder("P")==19 and 0 not in s.bases and not scenes.announced:
		signal_text = "林川  「球给我。满垒也让我投。」"
		scenes.announced = true
	if s.batter()==24 and talents.debut:
		signal_text = "青汐高中   ·   代打，宫泽。背号 14。"
	elif s.side==1 and s.inning>=s.innings and s.score[1]<=s.score[0] and 24 in bench() and s.cursor[1]==7:
		signal_text = "宫泽在待打区热身。死球换人可安排代打。"

func next_pitch() -> void:
	if match_state.finished or ruling.get("status")!="committed": return
	new_plate = ruling.completed or match_state.side!=ruling.before.side
	ready_pitch()
	decide()

func may_change() -> bool:
	return not match_state.finished and state in [SELECT,AIM,READY] and not resolved

func bench() -> Array:
	var remaining := []
	for uid in eligible:
		if uid not in match_state.order[1] and uid not in unavailable: remaining.append(uid)
	return remaining

func can_replace(line: Array, positions: Array) -> String:
	if not may_change(): return "请在下一球开投前换人"
	var s := match_state
	var options: Array = s.order[1]+bench()
	for i in mini(line.size(),9):
		if line[i] in s.order[1] and s.order[1][i]!=line[i]: return "比赛中不能改变原棒次"
	var problem := season.valid_line(line,positions,options,s.side==0)
	if problem!="": return problem
	if s.side==1 and defense_for(line,positions).is_empty(): return "换边前将没有可用的适任投手或捕手"
	return ""

func defense_for(line: Array, positions: Array) -> Array:
	var complete := line.duplicate()
	for role in ["P","C"]:
		var i := positions.find(role)
		if i<0: return []
		if Year.penalty(season.player(complete[i]),role)<18: continue
		var substitute := 0
		for uid in bench():
			if uid not in complete and Year.penalty(season.player(uid),role)<18:
				substitute = uid
				break
		if not substitute: return []
		complete[i] = substitute
	return complete

func apply_changes(line: Array, positions: Array) -> String:
	var problem := can_replace(line,positions)
	if problem!="": return problem
	var later := defense_for(line,positions)
	next_defense = later if later!=line else []
	_replace(line,positions)
	ready_pitch()
	if new_plate and reason!="已预约接管": decide()
	else: _story_signal()
	return ""

func _replace(line: Array, positions: Array) -> void:
	var s := match_state
	for i in 9:
		var old: int = s.order[1][i]
		var uid: int = line[i]
		if old==uid: continue
		unavailable.append(old)
		var base: int = s.bases.find(old)
		if base>=0: s.bases[base] = uid
		if uid==24 and s.side==1 and i==s.cursor[1]: talents.debut = true
		substitutions.append({"out":old,"in":uid,"slot":i+1,"after":s.version,"bag":base+1})
	s.order[1] = line.duplicate()
	roles = positions.duplicate()
	_update_positions()

func _begin() -> void:
	_pinch_entered = talents.debut and match_state.batter()==24
	for i in 9:
		var uid: int = match_state.order[1][i]
		if match_state.side==0:
			if appearances.get(uid,"")!="P": appearances[uid] = roles[i]
		elif not appearances.has(uid) and (match_state.batter()==uid or uid in match_state.bases):
			appearances[uid] = "PH" if uid not in season.d.order else roles[i]
	super()
	# The ballpark may next render this pitch months after the game.
	for side in 2:
		var cells := PackedStringArray()
		for j in 9:
			var runs = match_state.lines[j][side] if j<match_state.lines.size() else null
			cells.append("-" if runs==null else "×" if runs<0 else str(runs))
		tape.board.append("%s      %s     %d   %d"%[match_state.teams[side],"   ".join(cells),match_state.score[side],ump.book.teams[side].H])

func advance(seconds: float) -> void:
	var version := match_state.version
	super(seconds)
	if match_state.version==version: return
	if ruling.get("status")=="committed" and tape:
		_observe_pitch()
	if ruling.before.side==0: rest[ruling.before.pitcher] = match_state.stamina[1]
	if not human: batting = player_side==pitch_side

func _observe_pitch() -> void:
	scenes.committed(ump.book.latest(),tape,brain.last_style=="bait",13 in match_state.order[1] and 13 in appearances,_pinch_entered)

# This is the P4 AI-to-AI route. The controller can advance it in small
# batches so pause and take-over requests are accepted during long games.
func start_cpu() -> void:
	if not may_change() or human: return
	paused = false
	auto_field = true
	live.throws.manual = false
	if match_state.inning>=match_state.innings:
		var choices := talents.options(match_state,player_side)
		if choices.size(): awaken(player_side,choices[0])
	batting = true
	start()
	batting = false
	prior = brain.anticipate()

func cpu_batch(steps: int) -> void:
	if state!=PLAY: start_cpu()
	for i in steps:
		if settled>=0 or paused or human: return
		advance(STEP)

func receipt() -> Dictionary:
	var s := match_state
	if not s.finished: return {}
	var point := ump.book.turning_point()
	var last := []
	var first_scorer := ""
	var first_side := -1
	var notes := ump.book.history()
	for entry in notes:
		if entry.scorers.size() and first_scorer=="":
			first_side = entry.side
			first_scorer = s.players[entry.scorers[0]].name
	# The scene concerns Hayashikawa's own delivery, even when the other
	# school pitched in the final half-inning.
	var from_mound := notes.filter(func(e): return e.pitcher==19)
	for entry in from_mound.slice(maxi(0,from_mound.size()-3)):
		last.append({"pitch":entry.pitch,"kind":entry.kind,"pos":entry.location,"call":entry.call,
			"batter":entry.batter_name,"pitcher":entry.pitcher_name,"id":entry.pitcher})
	var finale: bool = season.official(season.d.turn) and (s.winner==0 or season.d.turn==14)
	var retry := Clips.pack(recorded[last.back().pitch-1].tape) if finale and 13 in appearances and last.size() else {}
	var involved: Array = [point.batter,point.pitcher]+point.scorers
	for out in point.outs: involved.append(out.id)
	var tape_of_play: Tape = recorded[point.pitch-1].tape
	for e in tape_of_play.events:
		if e.actor and e.actor not in involved: involved.append(e.actor)
	if not tape_of_play.swing.hit: involved.append(tape_of_play.positions.C)
	var moment := {"game":s.game_id,"pitch":point.pitch,"inning":point.before.inning,"batter":point.batter_name,
		"pitcher":point.pitcher_name,"call":point.call,"involved":involved,"runs":point.scorers.size()}
	var facts := scenes.facts.duplicate(true)
	facts.relieved = 19 in unavailable and appearances.get(19)=="P"
	if visitors.key=="00-05" and s.pitch_count[0]>0:
		facts.ace = {"spent":s.stamina[0]<=0.0,"pitches":s.pitch_count[0],"conserve":visitors.conserve}
	var training := {}
	if 24 in season.d.members and season.d.turn==4 and not facts.ph:
		training = Facts.batting_film(season.player(24))
	return {"opposition":visitors.duplicate(true),"facts":facts,"film":training,"skills":ability_log.duplicate(true),
		"id":s.game_id,"finished":true,"winner":s.winner,"score":s.score.duplicate(),
		"lines":s.lines.duplicate(true),"hits":ump.book.teams[1].H,"strikeouts":ump.book.teams[1].K,
		"total":s.version,"teams":ump.book.teams.duplicate(true),"people":ump.book.people.duplicate(true),
		"appearances":appearances.duplicate(),"changes":substitutions.duplicate(true),"moment":moment,
		"walkoff_batter":notes.back().batter_name,"walkoff":notes.back().walkoff,"first_scorer":first_scorer,"first_side":first_side,"last_pitches":last,"final_pitch":retry,"clip":Clips.pack(tape_of_play)}
