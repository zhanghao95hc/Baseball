## G2 / H2. Observations only. The playback object never receives a live
## MatchState, controller, umpire, input source or random stream.
extends RefCounted
const Duel = preload("res://simulation/duel.gd")
var frames := []
var board := []
var events := []
var pitch: Duel.Pitch
var swing: Duel.Swing
var path: Duel.Flight
var row: Dictionary
var pitcher: Dictionary
var batting := false
var batter: int
var start := -.35
var end := 0.
var action_time := 0.
var finish_time := 0.
var field_start := INF
var caught_at := INF
var highlight := ""
var stealing := false
var attempt := {}
var positions := {}
var pending := []
var windup := 0.
var id := ""

func _init(d: Duel=null) -> void:
	if not d: return # A saved school clip supplies only the recorded samples.
	pitch = d.pitch
	row = d.row.duplicate()
	pitcher = d.pitcher_row.duplicate()
	batting = d.batting
	windup = d.windup
	batter = d.live.runners.batter
	positions = d.live.field.positions.duplicate()
	action_time = pitch.contact_time
	capture(d,true)

func capture(d: Duel, force := false) -> void:
	var p := d.live
	if not force:
		if not p.thief and not d.resolved: return
		if not p.thief and not d.path: return
		if d.t-frames[-1].t<.0416: return
	frames.append({"t":d.t,"ball":p.ball,"field":p.field.men.duplicate(true),
		"men":p.runners.men.duplicate(true),"send":p.throws.send.duplicate(),
		"target":p.throws.target,"leg":p.throws.leg.duplicate(),"guard":p.throws.guard,
		"acquired":p.acquired})

func seal(d: Duel) -> void:
	capture(d,true)
	var p := d.live
	var r := d.ruling
	id = r.id
	path = d.path
	swing = d.swing
	stealing = p.steal_play
	if path or stealing: field_start = p.start
	if r.caught: caught_at = p.start+p.first_touch
	var field := p.field
	attempt = {"acrobat":field.acrobat,"jumping":field.jumping,"pressed_at":field.pressed_at,
		"landed":field.landed,"failed":field.failed,"extension":field.extension}
	pending = r.pending.duplicate(true)
	events = d.ump.record(id).events
	finish_time = d.settled
	for e in events:
		if e.type in ["arrive","tag","step","wall","pole","control"]: finish_time = e.time
	end = maxf(pitch.glove_time,d.settled)+.42
	if r.walkoff: highlight = "再见球"
	elif field.landed and r.caught: highlight = "极限接杀"
	elif r.call in ["home_run","ground_double"] or (r.hit and (batter in r.bases.slice(1) or batter in r.scorers)):
		highlight = "长打"
	else:
		for e in events:
			if e.type=="tag" and e.pos.length()<2.: highlight = "本垒触杀"

func viewer() -> Duel:
	var ghost := Duel.new(pitch.samples[0],windup)
	ghost.batting = batting
	ghost.row = row
	ghost.pitcher_row = pitcher
	ghost.pitch = pitch
	ghost.swing = swing
	var stub := Duel.State.new("viewer")
	Duel.Roster.assign(stub)
	ghost.live = Duel.Live.new(Duel.Referee.new(stub),false,[])
	ghost.live.runners.batter = batter
	ghost.live.field.positions = positions
	ghost.live.result = {"pending":pending}
	ghost.live.steal_play = stealing
	ghost.live.start = field_start
	for k in attempt: ghost.live.field.set(k,attempt[k])
	return ghost

func _interpolate(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
	var target := {}
	for uid in a:
		var left: Dictionary = a[uid]
		var right: Dictionary = b[uid]
		var pose := left.duplicate()
		pose.pos = left.pos.lerp(right.pos,f)
		pose.steps = lerpf(left.steps,right.steps,f)
		pose.v = lerpf(left.v,right.v,f)
		target[uid] = pose
	return target

func seek(ghost: Duel, at: float) -> void:
	at = clampf(at,start,end)
	ghost.t = at
	ghost.path = path if at>=field_start else null
	ghost.aim = swing.aim
	var i := 0
	while i+1<frames.size() and frames[i+1].t<=at: i+=1
	var a: Dictionary = frames[i]
	var b: Dictionary = frames[mini(i+1,frames.size()-1)]
	var f := clampf((at-a.t)/maxf(.00001,b.t-a.t),0,1)
	var p := ghost.live
	p.now = maxf(0.,at-field_start)
	p.field.men = _interpolate(a.field,b.field,f)
	p.runners.men = _interpolate(a.men,b.men,f)
	p.acquired = a.acquired
	p.throws.send = a.send
	p.throws.guard = a.guard
	p.throws.leg = a.leg
	p.throws.target = a.target
	p.steal_play = stealing and at>=field_start
	p.ball = a.ball.lerp(b.ball,f)
	if ghost.path and not p.acquired:
		p.ball = path.position_at(p.now)
