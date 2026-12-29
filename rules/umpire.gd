## P2. One owner of a match state. A ticket represents one release, including retries.
## submit() accepts the next batch of observations and returns a detached result.
extends RefCounted
const State = preload("res://rules/match_state.gd")
const Book = preload("res://rules/scorebook.gd")
const Play = preload("res://rules/play.gd")
const Events = preload("res://rules/events.gd")
const RULESET := "C1-C6/1.0"
const BALANCE := "B1-B5/1.0"
var state: State
var book: Book
var diagnostics := []
var _open := {}
var _before := {}
var _events := []
var _records := {}

func _init(match_state: State) -> void:
	state = match_state
	book = Book.new(state.score)

func ticket(action := "take", info := {}) -> Dictionary:
	var number := state.version+1
	var packet := {"id":state.game_id+"/"+str(number),"game_id":state.game_id,
		"number":number,"plate":state.plate,"version":state.version,
		"ruleset":RULESET,"balance":BALANCE,"action":action,"kind":0,"speed":0.0,
		"cost":0.0,"focus":false,"steal":false,"streams":{},"commands":[]}
	for field in ["kind","speed","cost","focus","steal","streams","commands","location"]:
		if info.has(field):
			packet[field] = info[field]
	return packet.duplicate(true)

func record(id: String) -> Dictionary:
	return _records.get(id,{}).duplicate(true)

func _error(why: String) -> Dictionary:
	return {"status":"invalid","reason":why}

func _validate(p: Dictionary) -> String:
	if state.finished:
		return "game_over"
	var error := state.validation_error()
	if error!="":
		return error
	var expected := ticket()
	for key in ["id","game_id","number","plate","version","ruleset","balance"]:
		if p.get(key)!=expected[key]:
			return "stale_ticket"
	if p.get("action") not in ["take","normal","power","bunt"]:
		return "invalid_action"
	if not p.get("commands") is Array or not p.get("streams") is Dictionary:
		return "invalid_record"
	for key in ["cost","speed"]:
		if typeof(p.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(p[key]) or p[key]<0:
			return "invalid_pitch"
	if typeof(p.get("kind"))!=TYPE_INT or p.kind not in range(7):
		return "invalid_pitch"
	if p.has("location") and (not p.location is Vector3 or not p.location.is_finite()):
		return "invalid_pitch"
	if not p.get("focus") is bool or not p.get("steal") is bool:
		return "invalid_pitch"
	if p.focus and _open.is_empty() and state.focus[state.side]<=0:
		return "no_focus"
	if p.steal and (state.bases[0]==0 or state.bases[1]!=0):
		return "illegal_steal"
	if not _open.is_empty() and _open!=p:
		return "pitch_already_open"
	return ""

func _valid_subject(e: Dictionary) -> bool:
	for key in ["first_eta","angle","infielder_margin"]:
		if e.data.has(key) and (typeof(e.data[key]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(e.data[key])):
			return false
	if e.type in ["arrive","leave"]:
		if e.actor!=state.batter() and (e.actor==0 or e.actor not in state.bases):
			return false
	if e.type in ["control","deflect","throw","step","tag"] and e.actor not in state.order[1-state.side]:
		return false
	if e.type=="tag" and e.target!=state.batter() and (not e.target or e.target not in state.bases):
		return false
	if e.type in ["step","arrive","throw"] and e.target not in range(1,5):
		return false
	return true

func submit(packet: Dictionary, batch: Array) -> Dictionary:
	if not packet.get("id") is String:
		return _error("invalid_ticket")
	var id: String = packet.id
	if _records.has(id):
		if _records[id].ticket!=packet:
			return _error("ticket_mismatch")
		var receipt: Dictionary = _records[id].result.duplicate(true)
		receipt.duplicate_submission = true
		return receipt
	var error := _validate(packet)
	if error!="":
		return _error(error)
	var ordered := Events.normalize(_events+batch)
	if ordered.size()!=_events.size()+batch.size():
		return _error("invalid_event")
	for event in ordered:
		if not _valid_subject(event):
			return _error("invalid_subject")
	var before := state.snapshot() if _open.is_empty() else _before
	var result := Play.new(before,packet).evaluate(ordered)
	if result.status=="invalid":
		return result
	if _open.is_empty():
		_open = packet.duplicate(true)
		_before = before
		state.pitch_count[1-state.side] += 1
		state.stamina[1-state.side] = maxf(0,state.stamina[1-state.side]-packet.cost)
	state.focus[state.side] = before.focus[state.side]-int(result.used_focus)
	_events = ordered
	result.id = id
	result.before = _before
	if result.status=="live":
		return result.duplicate(true)
	var audit := {"ticket":_open,"events":_events,"before":_before}
	if result.status=="retry":
		diagnostics.append(audit.duplicate(true))
		# No game state except the release budget has been written yet.
		for key in ["pitch_count","stamina","focus"]:
			state.set(key,_before[key].duplicate())
		result.retry = _open.duplicate(true)
		result.reason = "stalled"
	else:
		state.finish_play(result)
		result.status = "committed"
		result.after = state.snapshot()
		result.next_batter = 0 if state.finished else state.batter()
		result.finished = state.finished
		var public_pitch := _open.duplicate(true)
		public_pitch.action = result.action
		public_pitch.batter_name = state.players[_before.batter].name
		public_pitch.pitcher_name = state.players[_before.pitcher].name
		book.write(public_pitch,_before,result.after,result)
		audit.result = result
		_records[id] = audit.duplicate(true)
	_open = {}
	_before = {}
	_events = []
	return result.duplicate(true)
