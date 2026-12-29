## P3. The extra players use the same two-link limbs, uniforms and equipment
## as the battery. Foot cadence follows actual distance, including reversals.
extends "res://actors/practice_lineup.gd"
const Duel = preload("res://simulation/duel.gd")
const Defense = preload("res://simulation/fielding.gd")
var rigs := {}
var box: Node3D
var active_hitter := 0

func _ready() -> void:
	pitcher.team = 0
	pitcher.jersey_number = "6"
	pitcher.scale.x = -1
	catcher.team = 0
	catcher.jersey_number = "7"
	hitter.team = 1
	hitter.jersey_number = "4"
	super()
	_readable(pitcher,true)
	box = K.node(self,"BatterSide")
	hitter.reparent(box,false)
	bat.reparent(box,false)

func _readable(rig: Player, mirrored: bool) -> void:
	for label in rig.find_children("*","Label3D",true,false):
		label.scale = Vector3(-1 if mirrored else 1,1,1)

func _player(uid: int, role: String) -> Player:
	if not rigs.has(uid):
		var rig := Player.new()
		rig.name = "Field%d"%uid
		rig.team = 1 if role=="Batter" else 0
		rig.jersey_number = str(uid%10)
		add_child(rig)
		rig.make(role)
		rigs[uid] = rig
	return rigs[uid]

func present_play(game: Duel, age: float) -> void:
	if active_hitter!=game.live.runners.batter:
		active_hitter = game.live.runners.batter
		box.scale = Vector3(-1 if game.row.left else 1,1,1)
		hitter.number_patch.text = str(active_hitter%10)
		_readable(hitter,game.row.left)
	present(game,age)
	var play := game.live
	var following := game.path!=null and play.now>=.115
	for actor in [pitcher,catcher,box]:
		actor.visible = not following
	for rig in rigs.values():
		rig.visible = false
	for m in play.field.men.values():
		if not following and m.role in ["P","C"]:
			continue
		var role := "Catcher" if m.role=="C" else "Fielder"
		_pose(_player(m.id,role),m,play,false)
	for m in play.runners.men.values():
		if (not following and m.origin==0) or (m.status=="out" and m.origin==0):
			continue
		if m.status=="home" and (play.result.pending.is_empty() or play.now>play.result.pending.back().time-play.start+.48):
			continue
		_pose(_player(m.id,"Batter"),m,play,true)
	if game.path:
		ball.position = play.ball
	ball.visible = game.path!=null or not (game.batting and age>=game.pitch.glove_time)

func _pose(rig: Player, m: Dictionary, play, runner: bool) -> void:
	rig.visible = true
	var t: float = play.now
	var point: Vector3 = m.pos
	var speed: float = m.v/m.top
	var face: Vector3 = m.face
	var pitch := 0.0
	var reach := 0.0
	var tag := false
	var low := 0.0
	var extension := 0.0
	if not runner:
		if m.task=="wind":
			pitch = clampf(1-(play.throws.send.at-t)/m.turn,0,1)
		elif t-m.release<.24:
			pitch = 1+(t-m.release)/.24
		if m.task in ["guard","tag"] or (m.task=="cover" and m.v==0):
			# Leave a lane on the foul side for the runner's foot.
			point += Vector3(.41,0,-.22) if m.pos.length()<2 else Vector3(0,0,-.33)
		var distance: float = point.distance_to(play.ball)
		if m.task=="tag":
			tag = true
		if m.task in ["cover","guard","chase","relay","tag","hold"] and speed<.25 and pitch==0:
			var aim := Defense.flat(play.ball)-point
			if aim.length()>.28:
				face = aim.normalized()
		if m.task=="chase" or t-m.receive<.20 or m.task in ["tag","guard","relay","cover"]:
			reach = 1-smoothstep(1.2,4.1,distance)
			low = reach*(1-smoothstep(.18,1.04,play.ball.y))
			extension = reach*smoothstep(1.58,2.28,play.ball.y)
	elif not m.away:
		point += Vector3(.16,0,.20)
		if m.status=="home":
			point += face*.72
	rig.position = point+Vector3.UP*F.elevation(point)
	if face.length_squared()>.01:
		rig.rotation.y = atan2(face.x,face.z)
	var phase_run: float = TAU*m.steps/3.83
	var cycle := sin(phase_run)*speed
	var load := sin(PI*minf(pitch,1))
	var follow := sin(PI*maxf(pitch-1,0))
	var hips := .86+.047*speed*cos(2*phase_run)+.045*speed-.27*low+.14*extension
	rig.pose(Vector3(0,hips,0),.19*cycle-.84*load+.57*follow,
		.18+.21*speed+.61*low+.36*follow-.27*extension,0,.08+.30*low-.28*extension)
	for i in 2:
		var sign_x := -1 if not i else 1
		var lift := maxf(0,cos(phase_run)*sign_x)*speed
		var foot := Vector3(sign_x*(.21-.09*speed+.12*low),lift*.30,sign_x*(cycle*.47+.26*load+.24*follow))
		rig.leg(i,foot,.19*sign_x*(1-speed),Vector3(.29*sign_x,.57,.86))
		rig.legs[i][0].rotation.x = lift*.96
	var hand := Vector3(-.29,hips+.18+.16*cycle,.24+.37*cycle)
	if pitch>0:
		hand = hand.lerp(Vector3(-.46,1.69,-.38),smoothstep(0,.6,pitch))
		hand = hand.lerp(Vector3(-.24,1.61,.57),smoothstep(.6,1,pitch))
		hand = hand.lerp(Vector3(.14,.89,.68),smoothstep(1,1.8,pitch))
	rig.arm(0,hand,Vector3(-.45,.96+.39*load,-.4))
	var left_hand := Vector3(.28,hips+.24-.11*cycle,.32-.34*cycle)
	if runner:
		rig.arm(1,left_hand,Vector3(.48,.97,-.34))
	else:
		var glove := left_hand.lerp(Vector3(.16,1.22,.64),load)
		if reach>0:
			var socket := rig.to_local(play.ball)
			var shoulder := rig.body.transform*Vector3(.21,.395,0)
			glove = glove.lerp(shoulder+(socket-shoulder).limit_length(.81),reach)
		rig.glove(glove,-.3+.77*low+.5*float(tag),Vector3(.51,.81,.08))
