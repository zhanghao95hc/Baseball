## Procedural P0 mannequin. Pose data is local to the player, with +Z forward.
## Limb endpoints drive the mesh and the actual ball sockets together.
extends Node3D
const K = preload("res://art/kit.gd")
const SKIN := "e9ac80"
const HAIR := "312431"
const TAN := "bb6c37"
const BROWN := "6a3929"
const BOOT := "1c2b3c"
const LIGHT := "fff6df"
var role: String
var jersey_number := ""
var number_patch: Label3D
var team := -1
var jersey: String
var trim: String
var cap: String
var pants: String
var body: Node3D
var head: Node3D
var mitt: Node3D
var hand_socket: Marker3D
var pocket: Marker3D
var arms := []
var legs := []

func make(kind: String) -> void:
	role = kind
	var visitor := role == "Batter" if team<0 else team==0
	jersey = "172e4a" if visitor else "f9f1d7"
	trim = "ff8737" if visitor else "047b78"
	cap = "102b48" if visitor else "065456"
	pants = "e5ebef" if visitor else "faf0d7"
	body = K.node(self,"Chest")
	head = K.node(self,"Head")
	_torso(visitor)
	_face(visitor)
	for s in [-1,1]:
		_limbs(s)
	hand_socket = Marker3D.new()
	hand_socket.name = "Fingertips"
	add_child(hand_socket)
	if role!="Batter":
		_glove()
	K.batch(head)
	K.batch(body)

func _torso(visitor: bool) -> void:
	# Waist, belt, tucked shirt, tapered chest and collar.
	K.oval(body,Vector3(0,0.005,0),Vector3(.211,.148,.145),pants)
	var top := K.rod(body,Vector3(0,.075,0),Vector3(0,.415,0),.183,jersey,1.28,24)
	top.scale.z *= .65
	K.oval(body,Vector3(0,.405,0),Vector3(.234,.092,.151),jersey,24)
	K.oval(body,Vector3(0,.112,0),Vector3(.198,.053,.137),jersey)
	var belt := K.rod(body,Vector3(0,.042,0),Vector3(0,.087,0),.195,cap,1.0,24)
	belt.scale.z *= .72
	K.box(body,Vector3(0,.063,.141),Vector3(.065,.036,.01),"a4b7ba")
	K.rod(body,Vector3(0,.44,0),Vector3(0,.595,0),.088,SKIN)
	K.rod(body,Vector3(0,.463,0),Vector3(0,.5,0),.123,cap,.92,24)
	var num := "7" if visitor else ("1" if role == "Pitcher" else "2")
	if jersey_number!="":
		num = jersey_number
	var letter := LIGHT if visitor else cap
	number_patch = K.letters(body,Vector3(0,.285,-.159),num,.26,letter,PI)
	K.letters(body,Vector3(0,.45,-.151),"H  A  K  U" if visitor else "Q I N G X I",.041,letter,PI)
	if role != "Catcher":
		K.letters(body,Vector3(0,.336,.166),"白 岬" if visitor else "青 汐",.091,letter)
		for i in 3:
			K.oval(body,Vector3(0,.15+i*.048,.145),Vector3(.007,.007,.006),trim,8)
		for s in [-1,1]:
			K.rod(body,Vector3(0,.38,.15),Vector3(.11*s,.475,.086),.009,trim)
	else:
		K.oval(body,Vector3(0,.282,.114),Vector3(.23,.27,.092),cap)
		for i in 6:
			K.box(body,Vector3(0,.139+i*.055,.194),Vector3(.31+i*.011,.044,.044),"146769")
		for s in [-1,1]:
			K.rod(body,Vector3(.15*s,.145,.2),Vector3(.19*s,.438,.20),.014,trim)
			K.oval(body,Vector3(.213*s,.427,.069),Vector3(.114,.087,.145),BOOT)

func _face(visitor: bool) -> void:
	# A compact original six-head silhouette with a low brim and a clear profile.
	K.oval(head,Vector3.ZERO,Vector3(.151,.177,.156),SKIN,24)
	K.oval(head,Vector3(0,.042,-.049),Vector3(.17,.166,.15),HAIR,24)
	for s in [-1,1]:
		K.oval(head,Vector3(s*.147,-.02,.006),Vector3(.028,.044,.026),SKIN)
		K.oval(head,Vector3(s*.137,.032,.055),Vector3(.019,.062,.029),HAIR)
		K.oval(head,Vector3(s*.060,-.015,.137),Vector3(.023,.024,.008),LIGHT)
		K.oval(head,Vector3(s*.057,-.015,.143),Vector3(.012,.020,.007),HAIR)
		K.rod(head,Vector3(s*.032,.008,.153),Vector3(s*.087,.025,.13),.009,HAIR)
	K.oval(head,Vector3(0,-.049,.146),Vector3(.016,.019,.018),"d89069")
	K.rod(head,Vector3(-.023,-.092,.13),Vector3(.023,-.092,.13),.005,BROWN)
	K.oval(head,Vector3(0,.087,-.013),Vector3(.181,.14,.192),cap,24)
	K.rod(head,Vector3(0,.055,-.015),Vector3(0,.116,-.015),.182,cap,.96,24)
	K.oval(head,Vector3(0,.06,.147),Vector3(.179,.017,.151),trim,24).rotation.x = .045
	K.oval(head,Vector3(0,.071,.14),Vector3(.178,.014,.149),cap,24).rotation.x = .042
	K.letters(head,Vector3(0,.135,.179),"H" if visitor else "Q",.082,trim if visitor else LIGHT)
	if role in ["Batter","Catcher"]:
		for s in [-1,1]:
			K.oval(head,Vector3(s*.157,.01,0),Vector3(.045,.119,.107),cap)
			K.oval(head,Vector3(s*.198,0,.008),Vector3(.009,.042,.044),trim)
			K.oval(head,Vector3(s*.202,0,.008),Vector3(.009,.029,.03),BOOT)
	if role=="Catcher":
		for s in [-1,1]:
			K.rod(head,Vector3(.157*s,.081,.105),Vector3(.121*s,-.162,.153),.017,BOOT)
			K.rod(head,Vector3(.053*s,.057,.195),Vector3(.046*s,-.166,.203),.009,BOOT)
		for y in [.045,-.052,-.104,-.156]:
			for s in [-1,1]:
				K.rod(head,Vector3(0,y,.204),Vector3(.151*s,y,.142),.011,BOOT)
		K.oval(head,Vector3(0,-.157,.11),Vector3(.113,.036,.084),cap)

func _glove() -> void:
	mitt = K.node(self,"Mitt")
	K.oval(mitt,Vector3(0,-.01,-.024),Vector3(.139,.15,.064),BROWN)
	K.oval(mitt,Vector3(0,-.012,.012),Vector3(.094,.099,.035),"87442b")
	for i in 6:
		var a := lerpf(-1.88,1.88,i/5.0)
		var at := Vector3(sin(a)*.113,cos(a)*.113,.032)
		K.oval(mitt,at,Vector3(.044,.066,.047),TAN).rotation.z = -a
		K.oval(mitt,at+Vector3(0,0,.043),Vector3(.025,.009,.009),BROWN).rotation.z = -a
	K.rod(mitt,Vector3(-.092,-.086,.03),Vector3(.092,-.086,.03),.019,TAN)
	pocket = Marker3D.new()
	pocket.name = "Pocket"
	mitt.add_child(pocket)
	pocket.position = Vector3(0,0,.076)
	K.batch(mitt)

func _limbs(s: int) -> void:
	var root := K.node(self,"Right" if s<0 else "Left")
	var shoe := K.node(root,"Cleat")
	K.oval(shoe,Vector3(0,.074,.061),Vector3(.088,.073,.167),BOOT)
	K.oval(shoe,Vector3(0,.032,.076),Vector3(.093,.029,.179),cap)
	for i in 3:
		K.box(shoe,Vector3(0,.14-i*.007,.063+i*.027),Vector3(.096,.013,.014),LIGHT)
	for sign_side in [-1,1]:
		K.rod(shoe,Vector3(sign_side*.082,.054,.01),Vector3(sign_side*.077,.088,.147),.009,trim)
	var thigh := K.rod(root,Vector3.ZERO,Vector3.UP,1.0,pants,.82,16)
	var lower := K.rod(root,Vector3.ZERO,Vector3.UP,1.0,cap,.80,16)
	var knee := K.oval(root,Vector3.ZERO,Vector3(.102,.102,.102),pants)
	var fold := K.rod(root,Vector3.ZERO,Vector3.UP,1,pants,.80)
	var stripe := K.rod(root,Vector3.ZERO,Vector3.UP,1,trim)
	var pad := K.rod(root,Vector3.ZERO,Vector3.UP,1,BOOT,.86)
	pad.visible = role=="Catcher"
	legs.append([shoe,thigh,lower,knee,fold,stripe,pad])
	var upper := K.rod(root,Vector3.ZERO,Vector3.UP,1,cap,.86)
	var shoulder := K.oval(root,Vector3.ZERO,Vector3(.111,.115,.113),jersey)
	var sleeve := K.rod(root,Vector3.ZERO,Vector3.UP,1,jersey,.91)
	var bands := [K.rod(root,Vector3.ZERO,Vector3.UP,1,trim),K.rod(root,Vector3.ZERO,Vector3.UP,1,trim)]
	bands[1].visible = role!="Batter"
	var elbow := K.oval(root,Vector3.ZERO,Vector3(.069,.069,.069),cap)
	var fore := K.rod(root,Vector3.ZERO,Vector3.UP,1,cap,.73)
	var cuff := K.rod(root,Vector3.ZERO,Vector3.UP,1,trim)
	var hand := K.oval(root,Vector3.ZERO,Vector3(.062,.064,.066),LIGHT if role=="Batter" else SKIN)
	arms.append([upper,shoulder,sleeve,bands,elbow,fore,cuff,hand])

func pose(center: Vector3, yaw: float, lean: float, look_yaw: float, nod: float, roll := 0.0) -> void:
	body.transform = Transform3D(Basis.from_euler(Vector3(lean,yaw,roll)),center)
	head.position = body.transform * Vector3(0,.671,.024)
	head.rotation = Vector3(nod,look_yaw,roll*.32)

func leg(i: int, foot: Vector3, yaw: float, knee_hint: Vector3) -> void:
	var limb: Array = legs[i]
	var hip := body.transform * Vector3(-.113 if i == 0 else .113,0,0)
	var ankle := foot + Vector3.UP*.113
	var knee := _bend(hip,ankle,knee_hint,.437)
	limb[0].position = foot
	limb[0].rotation.y = yaw
	K.place(limb[1],hip,knee,.12)
	K.place(limb[2],knee,ankle,.082)
	limb[3].position = knee
	K.place(limb[4],knee,knee.lerp(ankle,.38),.102)
	K.place(limb[5],knee.lerp(ankle,.43),knee.lerp(ankle,.49),.08)
	if role=="Catcher":
		K.place(limb[6],knee+Vector3(0,.018,.073),ankle+Vector3(0,0,.08),.097)

func arm(i: int, wrist: Vector3, hint: Vector3) -> void:
	var limb: Array = arms[i]
	var shoulder := body.transform * Vector3(-.211 if i == 0 else .211,.395,0)
	var elbow := _bend(shoulder,wrist,hint,.331)
	K.place(limb[0],shoulder,elbow,.076)
	limb[1].position = shoulder
	K.place(limb[2],shoulder,shoulder.lerp(elbow,.65),.109)
	for j in 2:
		K.place(limb[3][j],shoulder.lerp(elbow,.45+j*.12),shoulder.lerp(elbow,.51+j*.12),.107)
	limb[4].position = elbow
	K.place(limb[5],elbow,wrist,.068)
	K.place(limb[6],elbow.lerp(wrist,.77),elbow.lerp(wrist,.98),.059)
	limb[7].position = wrist
	if i==0:
		hand_socket.position = wrist + (wrist-elbow).normalized()*.069

func glove(target: Vector3, tilt: float, hint: Vector3, yaw := 0.0) -> void:
	mitt.rotation = Vector3(tilt,yaw,-.23)
	mitt.position = target - mitt.basis * pocket.position
	arm(1,mitt.position+mitt.basis*Vector3(0,-.057,-.059),hint)

static func _bend(start: Vector3, end: Vector3, hint: Vector3, half_length: float) -> Vector3:
	var axis := (end-start).normalized()
	var mid := (start+end)*.5
	var offset := sqrt(maxf(.00025,half_length*half_length-start.distance_squared_to(end)*.25))
	return mid + (hint-mid).slide(axis).normalized()*offset
