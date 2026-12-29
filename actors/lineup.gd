extends Node3D
const Player = preload("res://actors/player.gd")
const BallPath = preload("res://simulation/fastball.gd")
const F = preload("res://field/dimensions.gd")
const K = preload("res://art/kit.gd")

const RELEASE_TICK := 144
const RELEASE := 1.2
const END_TICK := 336
@onready var pitcher := Player.new()
@onready var hitter := Player.new()
@onready var catcher := Player.new()
var ball: Node3D
var bat: Node3D
var flight := BallPath.new()
var release_point: Vector3
var mitt_point: Vector3
var grip_points := PackedVector3Array()
var phase := ""
var time := 0.0

# Key poses in metres relative to the front of the rubber. The throwing shoulder
# rotates through the stride rather than sliding the whole player down the mound.
# [time, pelvis, yaw/lean/roll, wrist, glove pocket, elbow pole, trail foot, lead foot]
const KEYS := [
	[0.0,Vector3(0,1.17,0),Vector3(-.32,.09,0),Vector3(-.08,1.48,.294),Vector3(.035,1.54,.455),Vector3(-.57,1.05,.05),Vector3(-.14,0,-.07),Vector3(.2,0,.07)],
	[.33,Vector3(-.07,1.18,.01),Vector3(-.67,.02,0),Vector3(-.14,1.60,.29),Vector3(-.09,1.68,.445),Vector3(-.62,1.15,.08),Vector3(-.14,0,-.07),Vector3(.13,.12,.03)],
	[.61,Vector3(-.13,1.19,0),Vector3(-1.12,.08,.035),Vector3(-.26,1.63,.192),Vector3(-.237,1.71,.33),Vector3(-.55,1.22,-.3),Vector3(-.14,0,-.07),Vector3(.056,.49,.24)],
	[.86,Vector3(-.08,1.10,.27),Vector3(-1.20,.04,.06),Vector3(-.18,1.10,-.32),Vector3(-.105,1.56,1.01),Vector3(-.28,1.16,-.54),Vector3(-.14,0,-.07),Vector3(.18,.264,.91)],
	[1.04,Vector3(-.01,.97,.75),Vector3(-.83,.09,-.035),Vector3(-.5,1.72,.21),Vector3(.09,1.59,1.49),Vector3(-.76,1.41,.46),Vector3(-.13,.06,.08),Vector3(.18,0,1.285)],
	[1.13,Vector3(.005,.995,.91),Vector3(-.24,.28,-.06),Vector3(-.57,1.85,.85),Vector3(.32,1.43,1.35),Vector3(-.74,1.6,1.13),Vector3(-.12,.15,.22),Vector3(.18,0,1.285)],
	[1.20,Vector3(.025,1.015,1.075),Vector3(.31,.51,-.12),Vector3(-.48,1.797,1.642),Vector3(.365,1.34,1.285),Vector3(-.76,1.68,1.43),Vector3(-.21,.18,.43),Vector3(.18,0,1.285)],
	[1.30,Vector3(.063,.987,1.302),Vector3(.66,.82,-.12),Vector3(-.055,1.024,2.08),Vector3(.375,1.23,1.38),Vector3(-.34,1.12,1.98),Vector3(-.34,.47,.66),Vector3(.18,0,1.285)],
	[1.51,Vector3(.105,.98,1.48),Vector3(.75,1.03,0),Vector3(.41,.683,1.77),Vector3(.5,1.185,1.55),Vector3(.08,.80,1.95),Vector3(-.47,.65,.965),Vector3(.18,0,1.285)],
	[1.88,Vector3(.028,.968,1.58),Vector3(.29,.61,.07),Vector3(.192,.756,1.99),Vector3(.389,1.2,1.92),Vector3(-.44,.845,1.995),Vector3(-.467,.086,1.68),Vector3(.18,0,1.285)],
	[2.4,Vector3(-.054,.955,1.71),Vector3(-.1,.24,0),Vector3(-.20,1.141,2.08),Vector3(.041,1.211,2.197),Vector3(-.59,.852,1.83),Vector3(-.37,0,1.94),Vector3(.18,0,1.285)]
]

func _ready() -> void:
	for entry in [[pitcher,"Pitcher"],[hitter,"Batter"],[catcher,"Catcher"]]:
		var rig: Player = entry[0]
		rig.name = entry[1]
		add_child(rig)
		rig.make(entry[1])
	pitcher.position.z = F.RUBBER.z
	catcher.position.z = 1.30
	catcher.rotation.y = PI
	# Catcher remains in the scene, excluded only from the batting camera.
	for n in catcher.find_children("*","VisualInstance3D",true,false):
		n.layers = 2
	_bat()
	_baseball()
	_pitch(RELEASE)
	release_point = pitcher.hand_socket.global_position
	flight.build(release_point)
	mitt_point = flight.position_at(flight.glove_time)
	pose_at(0.0)

func _baseball() -> void:
	ball = K.node(self,"Baseball")
	K.oval(ball,Vector3.ZERO,Vector3.ONE*F.RADIUS,"fffef3",24)
	for side in [-1,1]:
		var prev := Vector3.ZERO
		for j in 25:
			var angle := TAU*j/24.0
			var x: float = side*(.019+.006*sin(2*angle))
			var rr := sqrt(F.RADIUS*F.RADIUS-x*x)
			var pos := Vector3(x,rr*cos(angle),rr*sin(angle))
			if j > 0:
				K.rod(ball,prev,pos,.00094,"c64230",1.0,5)
			prev=pos
	K.batch(ball)

func _bat() -> void:
	bat = K.node(self,"Bat")
	K.rod(bat,Vector3(0,-.115,0),Vector3(0,.215,0),.016,"382a31")
	K.rod(bat,Vector3(0,-.122,0),Vector3(0,-.095,0),.026,"d6a163",1,20)
	K.rod(bat,Vector3(0,.208,0),Vector3(0,.486,0),.016,"c58041",2.2,20)
	K.rod(bat,Vector3(0,.486,0),Vector3(0,.746,0),.0352,"ebba79",1,20)
	K.rod(bat,Vector3(0,.48,0),Vector3(0,.501,0),.0365,"934622",1,20)
	K.oval(bat,Vector3(0,.747,0),Vector3(.035,.012,.035),"e1a96b")

func _pitch(t: float) -> void:
	var i := 0
	while i < KEYS.size()-2 and KEYS[i+1][0]<t:
		i+=1
	var f := clampf(inverse_lerp(KEYS[i][0],KEYS[i+1][0],t),0,1)
	var poses := PackedVector3Array()
	for col in range(1,8):
		var a: Vector3 = KEYS[i][col]
		var b: Vector3 = KEYS[i+1][col]
		var prev: Vector3 = KEYS[maxi(i-1,0)][col]
		var after: Vector3 = KEYS[mini(i+2,KEYS.size()-1)][col]
		var pos := a.cubic_interpolate(b,prev,after,f)
		if col >= 6:
			# A planted foot stays planted at both ends of a stride.
			pos = a.lerp(b,smoothstep(0,1,f))
			pos.y += F.elevation(pitcher.position + pos)
		poses.append(pos)
	var angles := poses[1]
	pitcher.pose(poses[0],angles.x,angles.y,angles.x*.16,.085,angles.z)
	pitcher.leg(0,poses[5],-.95+.94*smoothstep(.98,1.47,t),Vector3(-.6,.60,1.13))
	pitcher.leg(1,poses[6],-.27,Vector3(-.19,1.46,1.99))
	pitcher.arm(0,poses[2],poses[4])
	var tuck := smoothstep(1.05,1.21,t) - smoothstep(1.88,2.36,t)
	var pocket: Vector3 = poses[3].lerp(pitcher.body.transform * Vector3(.13,.263,.382),tuck)
	var elbow: Vector3 = (poses[0]+Vector3(.52,.04,.39)).lerp(pitcher.body.transform*Vector3(.47,.02,.09),tuck)
	pitcher.glove(pocket,.16+.76*tuck,elbow,-.32-.57*tuck)
	pitcher.legs[0][0].rotation.x = .85 * (smoothstep(.917,1.32,t)-smoothstep(1.56,1.88,t))

func _batting(t: float) -> void:
	var coil := smoothstep(.56,1.22,t)-smoothstep(1.59,2.11,t)
	var tracking := smoothstep(1.44,1.72,t)-smoothstep(2.02,2.38,t)
	hitter.pose(Vector3(-.936,.895,-.237+.075*coil),1.35-.16*coil,.14,2.69-.63*tracking,.045+.20*tracking,-.09)
	hitter.leg(0,Vector3(-.963,0,.113),1.43,Vector3(-.55,.56,.22))
	hitter.leg(1,Vector3(-.927,0,-.622),1.99,Vector3(-.55,.56,-.747))
	var grip := Vector3(-.609,1.353+.043*coil,.095+.065*coil)
	var shaft := Vector3(-.76,.85+.16*coil,.49).normalized()
	bat.transform = Transform3D(K.basis_y(shaft),grip)
	grip_points = PackedVector3Array([grip+.065*shaft,grip-.044*shaft])
	hitter.arm(0,grip_points[0],Vector3(-.9,1.235,.62))
	hitter.arm(1,grip_points[1],Vector3(-.48,1.01,-.065))

func _receiving(t: float) -> void:
	var since := t - RELEASE - flight.glove_time
	var give := smoothstep(0,.08,since)-smoothstep(.08,.46,since)
	var target := mitt_point + Vector3(0,-.042,.075)*give
	var lift := smoothstep(-.45,-.06,since)
	target += (1.0-lift) * Vector3(-.072,.053,.027)
	catcher.pose(Vector3(0,.396,0),0,.243,0,-.058)
	for i in 2:
		var s := -1.0 if i==0 else 1.0
		catcher.leg(i,Vector3(s*.343,0,.113),s*.51,Vector3(.61*s,.78,.7))
	catcher.glove(catcher.to_local(target),-.07,Vector3(.58,.45,.31))
	catcher.arm(0,Vector3(-.236,.456,.017),Vector3(-.49,.64,-.24))

func pose_at(seconds: float) -> void:
	time = seconds
	_pitch(time)
	_batting(time)
	_receiving(time)
	var age := time-RELEASE
	if age < 0:
		ball.position = pitcher.hand_socket.global_position
		phase = "准备" if time == 0 else ("抬腿" if time<.74 else "跨步")
	elif age < flight.glove_time-.000001:
		ball.position = flight.position_at(age)
		phase = "飞行" if age < flight.plate_time-.000001 else "过板"
	else:
		ball.position = catcher.pocket.global_position
		phase = "接牢"
	ball.rotation.x = -clampf(age,0,flight.glove_time)*TAU*32
