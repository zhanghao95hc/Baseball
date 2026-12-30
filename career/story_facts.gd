## E3. Only called for pitches already committed by the common umpire.
## Values are immutable observations, never references back to a match.
extends RefCounted
const Zone = preload("res://rules/zone.gd")
var facts := {"baits":[],"loaded":0,"advance":0,"runner":0,"miss":0,"stop":0,"ph":0,"relieved":false}
var announced := false

static func advanced(entry: Dictionary) -> int:
	var before: Dictionary = entry.before
	if before.side!=1 or before.batter!=14 or before.score[1]>=before.score[0] or entry.action!="normal": return 0
	if entry.call not in ["fair","home_run","ground_double","catch"] and not entry.sac_fly: return 0
	for i in 3:
		var uid: int = before.bases[i]
		if not uid: continue
		if uid in entry.scorers: return uid
		if entry.after.side==1 and entry.after.bases.find(uid)>i: return uid
	return 0

func committed(entry: Dictionary, tape, bait: bool, observing: bool, pinch: bool) -> void:
	var b: Dictionary = entry.before
	var a: Dictionary = entry.after
	var seq: int = entry.pitch
	if b.pitcher==19 and not facts.loaded:
		if 0 not in b.bases or (a.side==0 and not a.finished and 0 not in a.bases):
			facts.loaded = seq
	if b.side==1:
		if not facts.advance:
			var runner := advanced(entry)
			if runner:
				facts.advance = seq
				facts.runner = runner
		if observing and bait and not Zone.contains(entry.location) and facts.baits.size()<2:
			facts.baits.append({"pitch":seq,"kind":entry.kind,"pos":entry.location,"take":entry.action=="take"})
		if pinch and b.batter==24 and not facts.ph: facts.ph = seq
		return
	if not tape.swing.hit: return
	var attempt: Dictionary = tape.attempt
	if attempt.acrobat==11 and not attempt.jumping and attempt.failed and not facts.miss:
		facts.miss = seq
		facts.stop = 0
	# A first touch by another fielder followed by a relay is not an interception.
	if facts.stop or seq==facts.miss: return
	for event in tape.events:
		if event.type=="control":
			if event.actor==11: facts.stop = seq
			break

# Record an actual normal swing off a training pitch. Separate state, scorebook
# and random streams keep this clip out of tournament statistics and rewards.
static func batting_film(p: Dictionary) -> Dictionary:
	var practice := preload("res://simulation/showcase.gd").new(preload("res://simulation/quick_game.gd").STANCE,1.2)
	practice.setup(1,1,{},24014)
	var s := practice.match_state
	s.game_id = "training-24"
	s.players[6].name = "练习投手"
	s.players[6].vmax = 120
	s.side = 1
	s.lines[0][1] = 0
	s.order[1][7] = 24
	s.players[24] = p.duplicate(true)
	s.players[24].position = "LF"
	s.cursor[1] = 7
	practice.ump = practice.Referee.new(s)
	practice.ready_pitch()
	practice.start()
	for i in 3200:
		if practice.t>=practice.pitch.contact_time-.145 and not practice.resolved:
			practice.aim = practice.pitch.contact
			practice.attempt(1)
		practice.advance(1./120.)
		if practice.settled>=0: break
	if practice.recorded.is_empty() or practice.swing.mode!=1: return {}
	var shot = practice.recorded[0].tape
	shot.highlight = "宫泽  /  留场练习"
	shot.board = ["青汐高中     练习场","宫泽     留场挥棒"]
	return preload("res://career/clip_store.gd").pack(shot)
