## D3. The simulation sends touches, never claims a base or awards a run.
extends RefCounted
const D = preload("res://simulation/fielding.gd")
const R = D.R
const E = preload("res://rules/events.gd")
const BAG = D.BAG
var men := {}
var selected := -1
var locked := true
var message := ""
var decision_at := -1.0
var batter: int
var first_occupied := false

func _init(state) -> void:
	batter = state.batter()
	first_occupied = state.bases[0]!=0
	var chain := true
	for origin in 4:
		var uid: int = batter if not origin else state.bases[origin-1]
		if not uid:
			chain = false
			continue
		men[uid] = {"id":uid,"origin":origin,"base":origin,"to":origin,"pos":BAG[origin],
			"status":"on","away":false,"forced":chain,"queued":false,"hold":false,"wait":0.0,
			"v":0.0,"touch":-100.0,"top":R.speed(state.players[uid]),"steps":0.0,"risk":"等接球",
			"face":Vector3(BAG[origin]).direction_to(BAG[origin+1])}

func start() -> void:
	var m: Dictionary = men[batter]
	m.to = 1
	m.away = true
	m.wait = .16
	m.risk = "击跑"

func select(origin: int) -> bool:
	if origin==-1:
		selected = origin
		return true
	for m in men.values():
		if m.origin==origin and m.status=="on":
			selected = origin
			return true
	return false

func command(forward: bool, t: float) -> void:
	message = ""
	for m in men.values():
		if m.status!="on" or (selected!=-1 and selected!=m.origin):
			continue
		if forward:
			if m.get("retouch",false):
				m.queued = true
				continue
			m.hold = false
			if m.away and m.to==m.base:
				_turn(m,m.base+1,t)
			elif m.to<4:
				m.queued = true
				message = "等接球后出发" if locked and m.origin else "已排队进垒"
		else:
			m.queued = false
			m.hold = true
			if m.forced and (not locked or not m.origin):
				message = "强迫进垒，不能退回"
			elif m.away and m.to!=m.base:
				_turn(m,m.base,t)
				message = "转身回垒"
			else:
				message = "留垒"

func _turn(m: Dictionary, base: int, t: float) -> void:
	m.to = base
	m.wait = t+.22
	m.v = 0.0

func _blocked(m: Dictionary) -> bool:
	for lead in men.values():
		if lead.status!="on" or lead.origin<=m.origin:
			continue
		# A forced runner vacates their CURRENT bag, but has priority on
		# their next one. A faster trailing runner cannot take both.
		if lead.base<m.base+1 or (lead.base==m.base+1 and not lead.forced):
			return true
	return false

func release(t: float, caught: bool) -> void:
	if not locked:
		return
	locked = false
	decision_at = t
	if caught:
		for m in men.values():
			m.forced = false

func update(result: Dictionary) -> void:
	for out in result.outs:
		var player: Dictionary = men[out.id]
		player.status = "out"
		player.v = 0.0
		for m in men.values():
			if m.origin>player.origin:
				m.forced = false
	for run in result.pending:
		men[run.id].status = "home"

static func eta(m: Dictionary, t: float) -> float:
	var target: int = m.to if m.away else m.base+1
	return maxf(m.wait,t)+R.travel(m.pos.distance_to(BAG[target]),m.top,m.v)

func consider(m: Dictionary, advantage: float, caught: bool) -> void:
	var limit := .60 if caught and m.base==3 else .45
	m.risk = "可走" if advantage>=limit else "接近" if advantage>-.40 else "危险"
	if m.hold or m.away or m.forced:
		return
	if advantage>=limit:
		m.queued = true

func move(t: float, release_time: float, events: Array) -> void:
	var ids := men.keys()
	ids.reverse()
	for uid in ids:
		var m: Dictionary = men[uid]
		if m.status!="on" or t<m.wait or (locked and m.origin!=0):
			continue
		if not m.away and (m.queued or m.forced):
			if not m.forced and _blocked(m):
				m.risk = "前垒有人"
				m.v = 0.0
				m.queued = false
				continue
			m.to = m.base+1
			m.away = true
			m.queued = false
			events.append(E.at(release_time+t,"leave",uid))
		if not m.away:
			m.v = 0.0
			continue
		if not m.forced and m.to!=m.base and _blocked(m):
			_turn(m,m.base,t)
			continue
		var dest: Vector3 = BAG[m.to]
		var d: float = m.pos.distance_to(dest)
		if d>.0001:
			m.face = m.pos.direction_to(dest)
		var v0: float = m.v
		m.v = minf(m.top,m.v+D.DT*m.top/R.ACCEL)
		var stride: float = (v0+m.v)*.5*D.DT
		# On a long fly the batter can reach first before the lead runner
		# has been forced off the bag. Do not record a touch the umpire
		# must reject while the first-base runner is waiting to tag up.
		if locked and m.origin==0 and d<stride+.15 and first_occupied:
			m.v = 0.0
			continue
		m.pos = m.pos.move_toward(dest,stride)
		m.steps += minf(d,stride)
		if d<=stride:
			var at := t-D.DT*(1-d/stride)
			events.append(E.at(release_time+at,"arrive",uid,m.to,dest))
			m.away = false
			m.base = m.to
			m.touch = t
			m.retouch = false
			m.forced = false
			if m.base==4:
				m.queued = false
				m.status = "home"
				m.v = 0.0
			elif not m.queued:
				m.v = 0.0
				m.risk = "到垒"
