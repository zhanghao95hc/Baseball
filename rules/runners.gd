## C4. Each runner keeps the last legally touched base, even while off it.
## The force chain can only shrink after fair contact.
extends RefCounted

var batter: int
var initial: Array
var occupied := {}
var outs := []
var pending := []
var notes := []
var first_time := -1.0
var advanced := false
var caught := false

func _init(before: Dictionary) -> void:
	batter = before.batter
	initial = before.bases.duplicate()
	for i in 3:
		if initial[i]!=0:
			_add(initial[i],i+1)

func _add(uid: int, origin: int) -> void:
	occupied[uid] = {"origin":origin,"base":origin,"away":origin==0,
		"left":-1.0,"forced":false,"retouch":false,"touch":-1.0}

func start_batter() -> void:
	_add(batter,0)

func force_chain() -> void:
	if not occupied.has(batter):
		return
	occupied[batter].forced = occupied[batter].base==0
	for uid in initial:
		if uid==0 or not occupied.has(uid):
			break
		var r: Dictionary = occupied[uid]
		if r.base==r.origin:
			r.forced = true

func retire(uid: int, reason: String, at: float) -> void:
	if not occupied.has(uid):
		return
	var from: int = occupied[uid].origin
	occupied.erase(uid)
	outs.append({"id":uid,"kind":reason,"time":at})
	for runner in occupied.values():
		if runner.origin>from:
			runner.forced = false

func catch_ball(first: float, control: float) -> void:
	caught = true
	retire(batter,"catch",control)
	# Retouch is timed from first contact, not from the later secure catch.
	for r in occupied.values():
		r.forced = false
		if r.left<0:
			r.away = false
		elif r.left<first:
			r.retouch = true
			r.base = r.origin
			r.away = true
	for i in range(pending.size()-1,-1,-1):
		var run: Dictionary = pending[i]
		if run.left>=first:
			continue
		pending.remove_at(i)
		_add(run.id,run.origin)
		occupied[run.id].retouch = true
		occupied[run.id].away = true

func leave(uid: int, at: float) -> void:
	if not occupied.has(uid):
		return
	var r: Dictionary = occupied[uid]
	if not r.away or r.left<0:
		r.left = at
	r.away = true

func _note(uid: int, text: String, at: float) -> void:
	notes.append({"id":uid,"kind":text,"time":at})

func arrive(uid: int, base: int, at: float) -> void:
	if not occupied.has(uid):
		return
	var r: Dictionary = occupied[uid]
	if r.retouch and base!=r.origin:
		_note(uid,"retouch_required",at)
		return
	if base==r.base and base!=0 and not r.forced:
		r.away = false
		r.retouch = false
		r.left = -1.0
		_note(uid,"returned",at)
		return
	if base!=r.base+1 or r.retouch:
		_note(uid,"skip_base",at)
		return
	# A free runner cannot take the base reserved for a runner ahead.
	for other in occupied.values():
		if other.origin>r.origin and other.base<=base and not (other.forced and other.base==base):
			_note(uid,"yield",at)
			return
	r.base = base
	r.forced = false
	r.away = false
	r.touch = at
	if uid==batter and base==1:
		first_time = at
	elif uid!=batter:
		advanced = true
	if base==4:
		pending.append({"id":uid,"time":at,"left":r.left,"origin":r.origin})
		occupied.erase(uid)
	else:
		_note(uid,"safe",at)

func step(base: int, at: float) -> void:
	for uid in occupied.keys():
		var r: Dictionary = occupied[uid]
		if r.retouch and r.origin==base:
			retire(uid,"retouch",at)
			return
		if r.forced and r.base+1==base:
			retire(uid,"before_first" if uid==batter else "force",at)
			return
	_note(0,"no_force",at)

func tag(uid: int, at: float) -> void:
	if not occupied.has(uid):
		return
	var r: Dictionary = occupied[uid]
	if not r.away and not r.forced and not r.retouch:
		_note(uid,"safe",at)
		return
	var kind := "tag"
	if uid==batter and r.base==0:
		kind = "before_first"
	elif r.forced:
		kind = "force"
	elif r.retouch:
		kind = "retouch"
	retire(uid,kind,at)

func settled() -> bool:
	var taken := {}
	for r in occupied.values():
		if r.away or r.retouch or r.forced or r.base==0 or taken.has(r.base):
			return false
		taken[r.base] = true
	return true

func bases() -> Array:
	var result := [0,0,0]
	for uid in occupied:
		var r: Dictionary = occupied[uid]
		if r.base>0 and not r.forced and not r.retouch:
			result[r.base-1] = uid
	return result

func award(kind: String, at: float) -> void:
	# Dead-ball awards always restart from the pitch snapshot. Lead runners go first.
	occupied.clear()
	outs.clear()
	pending.clear()
	notes.clear()
	var chain := 0
	for uid in initial:
		if uid==0:
			break
		chain += 1
	for i in range(3,-1,-1):
		var uid: int = batter if i==0 else initial[i-1]
		if uid==0:
			continue
		_add(uid,i)
		var dest := 4
		if kind=="walk":
			dest = i+int(i<=chain)
		elif kind=="ground_double":
			dest = mini(4,i+2)
		for base in range(i+1,dest+1):
			arrive(uid,base,at)
