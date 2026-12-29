## Shared geometry for the blockout and jointed character rigs.
extends RefCounted

static var paint_cache := {}
static var mesh_cache := {}
static var font: SystemFont

static func face() -> SystemFont:
	if font == null:
		font = SystemFont.new()
		font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC"])
		font.font_weight = 650
	return font

static func paint(hex: String) -> StandardMaterial3D:
	if not paint_cache.has(hex):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(hex)
		m.roughness = 0.84
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		paint_cache[hex] = m
	return paint_cache[hex]

static func node(parent: Node3D, label: String, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = label
	parent.add_child(n)
	n.position = pos
	return n

static func piece(parent: Node3D, geo: Mesh, color: String, pos: Vector3, size: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = geo
	n.material_override = paint(color)
	parent.add_child(n)
	n.position = pos
	n.scale = size
	return n

static func box(parent: Node3D, pos: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	if not mesh_cache.has("box"):
		mesh_cache.box = BoxMesh.new()
	return piece(parent, mesh_cache.box, color, pos, size)

static func oval(parent: Node3D, pos: Vector3, radii: Vector3, color: String, sides := 16) -> MeshInstance3D:
	if not mesh_cache.has(sides):
		var sphere := SphereMesh.new()
		sphere.radial_segments = sides
		sphere.rings = sides / 2
		sphere.height = 1
		mesh_cache[sides] = sphere
	return piece(parent, mesh_cache[sides], color, pos, radii * 2.0)

static func basis_y(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.98 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))

static func place(n: Node3D, a: Vector3, b: Vector3, r: float, depth := 1.0) -> void:
	n.transform = Transform3D(basis_y(b - a).scaled_local(Vector3(r, a.distance_to(b), r * depth)), (a + b) * 0.5)

static func rod(parent: Node3D, a: Vector3, b: Vector3, r: float, color: String, end := 1.0, sides := 12) -> MeshInstance3D:
	var key := Vector2(sides, end)
	if not mesh_cache.has(key):
		var tube := CylinderMesh.new()
		tube.height = 1.0
		tube.bottom_radius = 1.0
		tube.top_radius = end
		tube.radial_segments = sides
		tube.rings = 0
		mesh_cache[key] = tube
	var n := piece(parent, mesh_cache[key], color, Vector3.ZERO, Vector3.ONE)
	place(n, a, b, r)
	return n

static func board(parent: Node3D, a: Vector3, b: Vector3, height: float, thickness: float, color: String) -> MeshInstance3D:
	var n := box(parent, (a+b)*0.5, Vector3(a.distance_to(b),height,thickness), color)
	n.rotation.y = -atan2(b.z-a.z, b.x-a.x)
	return n

static func letters(parent: Node3D, pos: Vector3, value: String, size: float, color: String, yaw := 0.0) -> Label3D:
	var n := Label3D.new()
	n.text = value
	n.font = face()
	n.font_size = 80
	n.outline_size = 0
	n.pixel_size = size / 80.0
	n.modulate = Color(color)
	n.double_sided = false
	n.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	n.shaded = false
	parent.add_child(n)
	n.position = pos
	n.rotation.y = yaw
	return n

## Indexed, upward-facing ground, including the slope of the mound.
static func ground(parent: Node3D, vertices: PackedVector3Array, indices: PackedInt32Array, mat: Material) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_material(mat)
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i+1]]
		var d := vertices[indices[i+2]]
		var normal := (d-a).cross(b-a).normalized()
		s.set_normal(normal if normal.y > 0 else -normal)
		s.add_vertex(a)
		s.add_vertex(b if normal.y > 0 else d)
		s.add_vertex(d if normal.y > 0 else b)
	var n := MeshInstance3D.new()
	n.mesh = s.commit()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)

static func polygon(parent: Node3D, pts: PackedVector3Array, mat: Material) -> void:
	var planar := PackedVector2Array()
	for p in pts:
		planar.append(Vector2(p.x,p.z))
	ground(parent, pts, Geometry2D.triangulate_polygon(planar), mat)

## Collapse repeated props within one sector, preserving frustum culling by sector.
static func batch(parent: Node3D) -> void:
	var groups := {}
	for n in parent.get_children():
		if n is MeshInstance3D and n.material_override != null:
			var key := Vector2i(n.mesh.get_instance_id() & 0x7fffffff, n.material_override.get_instance_id() & 0x7fffffff)
			if not groups.has(key):
				groups[key] = []
			groups[key].append(n)
	for items in groups.values():
		if items.size() < 3:
			continue
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = items[0].mesh
		multi.instance_count = items.size()
		var n := MultiMeshInstance3D.new()
		n.multimesh = multi
		n.material_override = items[0].material_override
		parent.add_child(n)
		for i in items.size():
			multi.set_instance_transform(i, items[i].transform)
			items[i].free()
