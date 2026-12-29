## Shallow stands and coastal silhouettes. These are modular proxy meshes for P0.
extends RefCounted
const K = preload("res://art/kit.gd")
const DARK := "154654"
const RAIL := "7a989e"
const CONCRETE := "ccd1c9"
const IVORY := "fff6d9"
const TEAL := "177576"

static func build(p: Node3D) -> void:
	var end := K.node(p,"CenterField")
	K.box(end,Vector3(0,5.1,-125),Vector3(31,10,1.4),"143947")
	K.box(end,Vector3(0,10.1,-125),Vector3(31.6,0.3,2.1),TEAL)
	K.letters(end,Vector3(-7.5,1.7,-119.25),"120",1.22,IVORY)
	_scoreboard(end)
	_stand(p,Vector3(0,0,12),PI,32,9,true)
	for side in [-1,1]:
		_stand(p,Vector3(24.8*side,0,-3.2),-side*2.43,24,7,false)
		_stand(p,Vector3(47.9*side,0,-28.2),-side*2.49,33,5,false)
		_lights(p,Vector3(38*side,0,-9))
		_lights(p,Vector3(61*side,0,-102))
		_lights(p,Vector3(14*side,0,20))
		_school(p,Vector3(54*side,0,45),-side*2.6)
		_school(p,Vector3(101*side,0,-72),-side*1.24)
		_school(p,Vector3(67*side,0,-138),-side*0.48)
	for i in [-1,0,1]:
		var x: float = i*5.0
		K.rod(end,Vector3(x,10,-125),Vector3(x,16,-125),0.065,RAIL)
		K.box(end,Vector3(x+1.25,15,-125),Vector3(2.55,1.5,0.05),["f58d58",IVORY,TEAL][i+1])
	K.batch(end)
	_coast(p)

static func _scoreboard(p: Node3D) -> void:
	var sign := K.node(p,"Scoreboard",Vector3(37,0,-117))
	sign.rotation.y = -0.37
	for x in [-7,7]:
		K.box(sign,Vector3(x,4,0),Vector3(0.85,8,1.5),DARK)
	K.box(sign,Vector3(0,10,0),Vector3(23,10,1),DARK)
	K.box(sign,Vector3(0,10,0.55),Vector3(22,9,0.18),"112b36")
	K.box(sign,Vector3(0,15.1,0),Vector3(24,0.35,2),TEAL)
	K.letters(sign,Vector3(0,13.15,0.71),"青 汐 高 中 棒 球 场",1.55,IVORY)
	K.letters(sign,Vector3(0,10.6,0.71),"TEAM     1   2   3   4   5   6   7   8   9     R   H",0.95,"bfd1b1")
	K.letters(sign,Vector3(0,8.7,0.71),"白岬      -   -   -   -   -   -   -   -   -     0   0",1.0,IVORY).name = "AwayLine"
	K.letters(sign,Vector3(0,6.9,0.71),"青汐      -   -   -   -   -   -   -   -   -     0   0",1.0,IVORY).name = "HomeLine"
	K.batch(sign)

static func _stand(root: Node3D, pos: Vector3, yaw: float, width: int, rows: int, home: bool) -> void:
	var p := K.node(root,"Stand",pos)
	p.rotation.y = yaw
	var wide := float(width)
	K.box(p,Vector3(0,1.14,0),Vector3(wide,2.34,0.38),DARK)
	K.box(p,Vector3(0,2.32,0),Vector3(wide,0.10,0.5),TEAL)
	for i in rows:
		K.box(p,Vector3(0,2.0+i*0.43,-i*0.88-0.7),Vector3(wide,0.54,0.94),CONCRETE)
		for k in 4:
			var x := wide*((k+0.5)/4.0-0.5)
			K.box(p,Vector3(x,2.47+i*0.43,-i*0.88-0.81),Vector3(wide/4.0-1.25,0.41,0.47),"468782" if k%2 else "519e91")
	for i in range(0,width+1,4):
		var x := float(i) - wide/2
		K.box(p,Vector3(x,3.4,-rows*0.88),Vector3(0.23,8.1,0.3),IVORY)
		K.box(p,Vector3(x,3.6,-0.05),Vector3(0.07,3.0,0.07),RAIL)
	for i in range(3):
		K.box(p,Vector3(0,2.5+i*0.46,0),Vector3(wide,0.07,0.08),RAIL)
	if rows >= 7:
		K.box(p,Vector3(0,7.57,-3.9),Vector3(wide+0.75,0.24,9),IVORY).rotation.x = -0.06
		K.box(p,Vector3(0,7.65,0.65),Vector3(wide+0.75,0.55,0.25),TEAL)
		for s in [-1,1]:
			K.rod(p,Vector3((wide/2-1)*s,2.4,0),Vector3((wide/2-1)*s,7.6,0),0.117,IVORY)
	if home:
		# Behind the plate a solid lower pad and a light backstop, not across the camera.
		K.box(p,Vector3(0,1.31,0.31),Vector3(12,2.68,0.29),"123e49")
		K.letters(p,Vector3(-.1,2.18,0.51),"青 汐 高 中   /   Q I N G X I",0.40,"acd2ca")
		for side in [-1,1]:
			K.rod(p,Vector3(7*side,0,0.55),Vector3(7*side,10,0.55),0.085,RAIL)
		for i in range(-14,15):
			K.box(p,Vector3(i*0.5,6.2,0.55),Vector3(0.014,7.3,0.014),DARK)
		for i in 15:
			K.box(p,Vector3(0,2.8+i*0.5,0.55),Vector3(14,0.014,0.014),DARK)
	else:
		K.box(p,Vector3(0,1.15,0.3),Vector3(11,2.3,0.24),"103444")
		K.box(p,Vector3(0,0.57,1.0),Vector3(11,0.2,0.82),CONCRETE)
		K.box(p,Vector3(0,2.35,1.21),Vector3(12,0.24,2.5),TEAL)
	K.batch(p)

static func _lights(root: Node3D, pos: Vector3) -> void:
	var p := K.node(root,"Floodlights",pos)
	p.look_at(Vector3(0,0,-35),Vector3.UP,true)
	for s in [-1,1]:
		K.rod(p,Vector3(s*1.2,0,0),Vector3(s*0.5,21,0),0.23,RAIL,0.68)
	for i in 8:
		K.rod(p,Vector3(-1+i*.066,i*2.5,0),Vector3(1-i*.066,i*2.5+2.5,0),0.068,RAIL)
	K.box(p,Vector3(0,21,0),Vector3(7.3,3.55,0.28),DARK)
	for col in 8:
		for row in 4:
			K.rod(p,Vector3((col-3.5)*0.89,19.8+row*0.82,0.16),Vector3((col-3.5)*0.89,19.8+row*0.82,0.4),0.34,IVORY,0.8,8)
	K.batch(p)

static func _school(root: Node3D, pos: Vector3, yaw: float) -> void:
	var p := K.node(root,"School",pos)
	p.rotation.y = yaw
	K.box(p,Vector3(0,6.25,0),Vector3(42,12.5,11),CONCRETE)
	K.box(p,Vector3(0,12.65,0),Vector3(43,0.37,11.8),IVORY)
	K.box(p,Vector3(-10,14.4,0),Vector3(7,3.4,5),IVORY)
	for i in 3:
		for j in 13:
			K.box(p,Vector3((j-6)*3.1,2.3+i*3.9,5.56),Vector3(2.7,2.18,0.12),"456677" if (i+j)%3 else "85a9ae")
			K.box(p,Vector3((j-6)*3.1,2.3+i*3.9,5.68),Vector3(0.12,2.18,0.12),IVORY)
		K.box(p,Vector3(0,3.55+i*3.9,5.83),Vector3(42,0.22,0.9),IVORY)
	K.batch(p)

static func _coast(root: Node3D) -> void:
	var p := K.node(root,"Coast")
	K.box(p,Vector3(0,-3.2,-70),Vector3(870,0.1,870),"368fa5")
	# Keep the campus on land at every survey angle. The outer paths lie below the playing surface.
	K.box(p,Vector3(0,-1.77,-47),Vector3(267,3.4,224),"639565")
	K.box(p,Vector3(0,-1.68,-45),Vector3(278,3.1,229),"799885")
	K.box(p,Vector3(0,-.091,-44),Vector3(189,.08,185),"93ab79")
	for s in [-1.0,1.0]:
		K.board(p,Vector3(s*11,-.03,21),Vector3(s*96,-.03,-78),.021,4.7,"c3bea4")
		K.board(p,Vector3(s*96,-.03,-78),Vector3(s*46,-.03,-128),.021,4.7,"c3bea4")
		K.board(p,Vector3(s*116,-.03,-105),Vector3(s*116,-.03,49),.021,4,"beb8a8")
		K.board(p,Vector3(s*40,-.03,34),Vector3(s*106,-.03,-62),.021,4,"beb8a8")
		for k in 4:
			K.box(p,Vector3(s*86,-.04,22+5*k),Vector3(16,.02,1.8),"9cbd73")
	K.box(p,Vector3(0,-.03,-128),Vector3(96,.021,4.7),"c3bea4")
	K.box(p,Vector3(0,-.03,26),Vector3(204,.021,5.0),"c3bea4")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1947
	for i in 65:
		var a := i*TAU/65
		var pos := Vector3(cos(a),0,sin(a))*rng.randf_range(220,285)
		K.oval(p,pos-Vector3.UP*7,Vector3(52,rng.randf_range(18,54),47),"729a9e" if i%2 else "89afb0",10)
	for i in 212:
		var a := i*TAU/212
		var pos := Vector3(cos(a)*123,0,sin(a)*99-49)
		if absf(pos.x)>37 and absf(pos.x)<93 and (pos.z>24 or pos.z < -114):
			continue
		pos.z += rng.randf_range(-2.2,2.2)
		var hh := rng.randf_range(4,11)
		K.oval(p,pos+Vector3(1,hh*.85,-1.55),Vector3(3.5,hh*.4,3.65),"377259",8)
		K.rod(p,pos,pos+Vector3.UP*hh,0.42,"554839",0.45,7)
		K.oval(p,pos+Vector3.UP*hh,Vector3(4,hh*.56,4),["3a805f","619255","327361","4c8b5c"][i%4],9)
	K.batch(p)
