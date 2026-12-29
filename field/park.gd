extends Node3D

const K = preload("res://art/kit.gd")
const F = preload("res://field/dimensions.gd")
const Stands = preload("res://field/surrounds.gd")
const TURF = preload("res://art/turf.gdshader")
const SKY = preload("res://art/afternoon.gdshader")
const WHITE := "fffbeb"
const FENCE := "18585d"
var soil := ShaderMaterial.new()
var turf := ShaderMaterial.new()
var anchors := {}

func _ready() -> void:
	_lighting()
	soil.shader = TURF
	soil.set_shader_parameter("clay",true)
	turf.shader = TURF
	var pitch := K.node(self,"Infield")
	_layout(pitch)
	K.batch(pitch)
	_wall()
	Stands.build(self)
	# Stable reference points for the inspection HUD and geometric tests.
	for pair in [["本垒",Vector3.ZERO],["一垒",F.FIRST],["二垒",F.SECOND],["三垒",F.THIRD],
			["投手板",F.RUBBER],["左外野",F.edge(-PI/4)],["中外野",F.edge(0)],["右外野",F.edge(PI/4)]]:
		var p: Vector3 = pair[1]
		if pair[0].ends_with("外野"):
			p.y = F.WALL
		var mark := Marker3D.new()
		mark.name = pair[0]
		mark.position = p
		add_child(mark)
		anchors[pair[0]] = mark

func _lighting() -> void:
	var env := Environment.new()
	var sk := Sky.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SKY
	sk.sky_material = sky_material
	env.sky = sk
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("daeaf9")
	env.ambient_light_energy = 0.59
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 3.3
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.ssao_enabled = true
		env.ssao_radius = 0.64
		env.ssao_intensity = 2.1
		env.ssao_power = 1.7
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 85
	env.fog_depth_end = 360
	env.fog_density = 0.42
	env.fog_light_color = Color("cbe6ef")
	env.fog_sky_affect = 0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -58, 0)
	sun.light_color = Color("fff1d7")
	sun.light_energy = 1.68
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.directional_shadow_max_distance = 130
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.21
	sun.directional_shadow_split_3 = 0.52
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	add_child(sun)

func _ring(p: Node3D, center: Vector3, r: float, material: Material) -> void:
	var v := PackedVector3Array()
	for i in 80:
		var a := i*TAU/80
		v.append(center+Vector3(cos(a)*r,0,sin(a)*r))
	K.polygon(p,v,material)

func _layout(p: Node3D) -> void:
	# Grass at ground level, dirt on the base paths and on the circular apron.
	var outside := PackedVector3Array([Vector3(-29,-0.018,17),Vector3(-86,-0.018,-66)])
	for i in 91:
		var a := deg_to_rad(i-45.0)
		outside.append(F.edge(a) * 1.09 + Vector3.DOWN * 0.018)
	outside.append(Vector3(86,-0.018,-66))
	outside.append(Vector3(29,-0.018,17))
	K.polygon(p,outside,turf)
	_ring(p,Vector3(0,-0.012,-19.0),28.5,soil)
	# Clip the infield with grass on all sides except the lane and corner cutouts.
	var lawn := PackedVector3Array()
	for a in [Vector3(0,-0.006,-2.6),Vector3(17,-0.006,-F.CORNER),Vector3(0,-0.006,-36.2),Vector3(-17,-0.006,-F.CORNER)]:
		lawn.append(a)
	K.polygon(p,lawn,turf)
	_ring(p,Vector3.ZERO,4.15,soil)
	for base in [F.FIRST,F.SECOND,F.THIRD]:
		_ring(p,base,3.4,soil)
		var pad := K.box(p,base+Vector3.UP*0.055,Vector3(0.45,0.11,0.45),WHITE)
		pad.rotation.y = PI/4
	# Flat rubber and high point are exactly 0.254 above home.
	var points := PackedVector3Array([F.MOUND_CENTER + Vector3.UP*(F.RUBBER.y-0.003)])
	var indices := PackedInt32Array()
	for r in [0.85, F.MOUND_RADIUS]:
		for i in 64:
			var a := TAU*i/64.0
			var spot := F.MOUND_CENTER + Vector3(cos(a)*r,0,sin(a)*r)
			spot.y = F.elevation(spot) - 0.003
			points.append(spot)
	for i in 64:
		var a := i+1
		var b := (i+1)%64+1
		indices.append_array([0,a,b,a,a+64,b,b,a+64,b+64])
	K.ground(p,points,indices,soil)
	K.box(p,F.RUBBER+Vector3(0,-0.001,-0.0762),Vector3(0.6096,0.002,0.1524),WHITE)
	_plate(p)
	for side in [-1.0,1.0]:
		var corner := F.edge(side*PI/4)
		var dir := corner.normalized()
		var perp := Vector3(side,0,1).normalized()
		K.board(p,dir*1.37,corner,0.012,0.088,WHITE)
		# Coach boxes, first-base lane and on-deck circles.
		var start := dir*20+perp*4.4
		K.board(p,start,start+dir*5,0.015,0.08,WHITE)
		for j in [0,5]:
			K.board(p,start+dir*j,start+dir*j+perp*1.1,0.015,0.08,WHITE)
		if side > 0:
			K.board(p,dir*13.716+perp*0.91,dir*F.BASE+perp*0.91,0.015,0.068,WHITE)
		_ring(p,Vector3(10*side,0.006,3.6),1.53,K.paint(WHITE))
		_ring(p,Vector3(10*side,0.012,3.6),1.44,soil)

func _plate(p: Node3D) -> void:
	for margin in [0.019,0.0]:
		var r: float = F.WIDTH/2 + margin
		var y := 0.004 if margin > 0 else 0.007
		K.polygon(p,PackedVector3Array([Vector3(0,y,margin),Vector3(r,y,-F.WIDTH/2),Vector3(r,y,F.FRONT-margin),Vector3(-r,y,F.FRONT-margin),Vector3(-r,y,-F.WIDTH/2)]),K.paint("4c3b31" if margin > 0 else WHITE))
	for s in [-1.0,1.0]:
		for x in [0.37,1.59]:
			K.box(p,Vector3(s*x,0.004,-0.22),Vector3(0.048,0.008,1.88),WHITE)
		for z in [-1.14,0.70]:
			K.box(p,Vector3(s*0.98,0.004,z),Vector3(1.22,0.008,0.044),WHITE)
		K.box(p,Vector3(s*0.55,0.004,1.66),Vector3(0.043,0.008,1.89),WHITE)
	K.box(p,Vector3(0,0.004,2.6),Vector3(1.14,0.008,0.043),WHITE)

func _wall() -> void:
	var wall := K.node(self,"Fence")
	var rim := PackedVector3Array()
	for i in 91:
		var a := deg_to_rad(i - 45.0)
		var b := F.edge(a)
		rim.append(b)
	for i in 90:
		var a := rim[i]
		var b := rim[i+1]
		K.board(wall,a+Vector3.UP*1.58,b+Vector3.UP*1.58,3.20,0.24,FENCE if i%2 else "1a6062")
		K.board(wall,a+Vector3.UP*3.14,b+Vector3.UP*3.14,0.12,0.26,"ffc852")
		var ra := a-a.normalized()*4.2
		var rb := b-b.normalized()*4.2
		K.polygon(wall,PackedVector3Array([a,b,rb,ra]),soil)
	for s in [-1.0,1.0]:
		var edge := F.edge(s*PI/4)
		K.rod(wall,edge,edge+Vector3.UP*14,0.12,"ffbc32")
		var a := edge+Vector3.UP*1.0
		var b := Vector3(15*s,1,5)
		K.board(wall,a,b,2.1,0.3,FENCE)
		K.board(wall,b,Vector3(6*s,1,12),2.1,0.3,FENCE)
		K.board(wall,Vector3(6*s,1,12),Vector3(15.8*s,1,12),2.1,0.32,FENCE)
		K.letters(wall,edge+Vector3(-s*3.9,1.7,1.3),"98",1.15,WHITE,-s*0.35)
	K.batch(wall)

# G3. Visual presets share the exact same ground, walls, and strike zone.
func set_light(mode: int) -> void:
	var env: Environment = find_children("*","WorldEnvironment",false,false)[0].environment
	var sun: DirectionalLight3D = find_children("*","DirectionalLight3D",false,false)[0]
	env.sky.sky_material.set_shader_parameter("light_mode",mode)
	env.ambient_light_color = Color(["daeaf9","ffd7ce","b3caf7","c6d7e2"][mode])
	env.ambient_light_energy = [.59,.53,.64,.87][mode]
	env.fog_light_color = Color(["cbe6ef","ffa077","183059","a5b2bd"][mode])
	sun.rotation_degrees = [Vector3(-34,-58,0),Vector3(-16,-53,0),Vector3(-61,46,0),Vector3(-50,-46,0)][mode]
	sun.light_color = Color(["fff1d7","ffb46b","e1efff","ebf4fe"][mode])
	sun.light_energy = [1.68,1.59,1.38,.54][mode]
	sun.shadow_enabled = mode!=3
