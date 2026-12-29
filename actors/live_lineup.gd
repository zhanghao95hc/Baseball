## P3. The extra players use the same two-link limbs, uniforms and equipment
## as the battery. Foot cadence follows actual distance, including reversals.
extends "res://actors/practice_lineup.gd"
const Duel = preload("res://simulation/duel.gd")
const Defense = preload("res://simulation/fielding.gd")
var rigs := {}
var box: Node3D
var active_hitter := 0
var field_team := 0
var full_game := false

func _ready() -> void:
	pitcher.team = field_team
	pitcher.jersey_number = "6" if field_team==0 else "9"
	pitcher.scale.x = -1 if field_team==0 else 1
	catcher.team = field_team
	catcher.jersey_number = "7" if field_team==0 else "3"
	hitter.team = 1-field_team
	hitter.jersey_number = "4"
	super()
	_readable(pitcher,field_team==0)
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
		rig.team = 1-field_team if role=="Batter" else field_team
		rig.jersey_number = str(uid%10)
		add_child(rig)
		rig.make(role)
		rigs[uid] = rig
	return rigs[uid]

func present_play(game: Duel, age: float) -> void:
	var mirror := -1 if game.pitcher_row.left else 1
	if signf(pitcher.scale.x)!=mirror:
		pitcher.scale.x = mirror
		_readable(pitcher,mirror<0)
	pitcher.number_patch.text = str(game.pitcher_row.get("number",6 if not field_team else 9))
	catcher.number_patch.text = str(game.live.field.men[game.live.field.positions.C].get("number",7 if not field_team else 3))
	if active_hitter!=game.live.runners.batter or (box.scale.x<0)!=game.row.left:
		active_hitter = game.live.runners.batter
		box.scale = Vector3(-1 if game.row.left else 1,1,1)
		hitter.number_patch.text = str(game.row.get("number",active_hitter%10))
		_readable(hitter,game.row.left)
	present(game,age)
	var play := game.live
	var following := (game.path!=null and play.now>=.115) or play.steal_play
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
		if (play.steal_play and m.origin==0) or (not following and m.origin==0) or (m.status=="out" and m.origin==0):
			continue
		if m.status=="home" and (play.result.pending.is_empty() or play.now>play.result.pending.back().time-play.start+.48):
			continue
		_pose(_player(m.id,"Batter"),m,play,true)
	if game.path or play.steal_play:
		ball.position = play.ball
	ball.visible = game.path!=null or play.steal_play or not (game.batting and age>=game.pitch.glove_time)

func _pose(rig: Player, m: Dictionary, play, runner: bool) -> void:
	rig.visible = true
	rig.number_patch.text = str(m.get("number",m.id%10))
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
	if full_game and not runner and m.id==play.field.acrobat:
		var since: float = t-play.field.pressed_at
		var recovery := 1.33 if play.field.failed else .68
		if since>=0. and since<recovery:
			_lunge(rig,m,play,since,recovery)
			return
	if full_game and runner and m.to>=2 and not m.queued:
		var remaining := point.distance_to(Defense.BAG[m.to])
		var slide := 1-smoothstep(.25,2.5,remaining) if m.away and m.to>m.base else 1-smoothstep(.12,.46,t-m.touch)
		if slide>0:
			_slide(rig,m,slide)
			return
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

# Lead foot reaches the simulation anchor at the end of a feet-first slide.
func _slide(rig: Player, m: Dictionary, amount: float) -> void:
	rig.position = m.pos-m.face*(.98*amount)
	rig.pose(Vector3(0,lerpf(.86,.18,amount),0),-.15*amount,.20-.92*amount,-.18*amount,.06)
	for i in 2:
		var side := 1 if i else -1
		var foot := Vector3(side*.14,0,0).lerp(Vector3(.04 if i else -.29,.016,.80 if i else .23),amount)
		rig.leg(i,foot,side*.13,Vector3(side*.45,.96,.64))
		rig.legs[i][0].rotation.x = -amount*.53
		rig.arm(i,Vector3(side*.32,1.07,.27).lerp(Vector3(.54*side,.82 if i else .16,-.39),amount),Vector3(.53*side,.30,-.54))

# G2/G3. A read-only final reaction. Reuse the team's existing runners.
func clear_for_result() -> void:
	visible = false
	for actor in [pitcher,catcher,box,ball]:
		actor.visible = false
	for actor in rigs.values():
		actor.visible = false

func salute(uid: int, side: int, seconds: float, tied: bool) -> void:
	visible = true
	var actor := _player(uid,"Batter")
	actor.visible = true
	var pulse := sin(seconds*4.2+side*.68)
	var raise := .65+.35*pulse
	var height := .845+.024*raise
	actor.position = Vector3(side*.52,0,-1.7+side*.055)
	actor.rotation.y = -side*(.97 if tied else .32)
	actor.pose(Vector3(0,height,0),-.04*side,.09 if tied else -.05,-side*.25,
		.1+.19*raise if tied else -.12+.05*raise,.035*side)
	for i in 2:
		var h := 1 if i else -1
		actor.leg(i,Vector3(h*.21,0,h*side*.12),h*.24,Vector3(h*.26,.48,.72))
		actor.legs[i][0].rotation.x = 0
		var hand := Vector3(h*.29,.90+.02*pulse,.23)
		if tied and h==-side:
			hand = Vector3(h*.24,1.05+.04*pulse,.39)
		elif not tied:
			hand = Vector3(h*(.42+.065*raise),1.52+.34*raise,.17)
		actor.arm(i,hand,Vector3(h*.64,1.19,-.28))

func _lunge(rig: Player, m: Dictionary, play, t: float, length: float) -> void:
	var rise := smoothstep(0,.16,t)
	var recover := smoothstep(length-.21,length,t)
	var reach := rise*(1.-recover)
	var jump: bool = play.field.jumping
	var height := .65*rise*(1.-smoothstep(.46,.68,t)) if jump else 0.
	var lean := 0. if jump else reach
	# A shoulder-high liner needs a lateral leap. Only a low liner takes
	# the glove to ground level. Keep the feet off the turf during the arc.
	var lift := smoothstep(.35,2.15,play.ball.y)*lean*(1.-smoothstep(.46,.65,t))
	var face: Vector3 = Defense.flat(play.ball)-m.pos
	if face.length()>.2: rig.rotation.y = atan2(face.x,face.z)-.11
	rig.position += rig.basis.z*lean*clampf(face.length()-.79,0.,play.field.extension)
	var hip := .86+height*1.21-.57*lean+1.15*lift
	rig.pose(Vector3(0,hip,0),.08,.15+lean*1.23-.53*lift-.16*height,0,-.23*reach)
	for i in 2:
		var h := 1. if i else -1.
		rig.leg(i,Vector3(h*.15,height+lift*.97+lean*(.05+.08*i),-.83*lean),h*.15,Vector3(h*.3,.62,.65))
		rig.legs[i][0].rotation.x = -.92*lean
	rig.arm(0,Vector3(-.36,hip+.18-.34*lean,.24+.49*reach),Vector3(-.52,hip,.15))
	var at := Vector3(.32,hip+.36,.46)
	var shoulder := rig.body.transform*Vector3(.21,.395,0)
	var ray := rig.to_local(play.ball)-shoulder
	rig.position += rig.basis*(ray-ray.limit_length(.79)).limit_length(.31)*reach*smoothstep(.28,.43,t)
	var target := shoulder+(rig.to_local(play.ball)-shoulder).limit_length(.79)
	rig.glove(at.lerp(target,reach),-.45*reach,Vector3(.49,hip+.22,.37))
