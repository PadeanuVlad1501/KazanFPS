class_name FoundryGeometry
extends Node3D
## Batches static opaque visuals by material. Collision is an aligned primitive
## or convex prism for each solid, never concave trimesh or invisible barriers.
var materials: Dictionary[StringName, StandardMaterial3D] = {}
var surfaces: Dictionary[StringName, SurfaceTool] = {}
var solid_count := 0
var triangle_count := 0
const TILE_METERS: float = 2.4


func begin() -> void:
	materials = FoundryMaterials.build()


func box(id: String, center: Vector3, size: Vector3, material: StringName, solid: bool = true) -> void:
	var a := size * 0.5
	var pts := PackedVector3Array([
		center + Vector3(-a.x, -a.y, -a.z), center + Vector3(a.x, -a.y, -a.z),
		center + Vector3(a.x, -a.y, a.z), center + Vector3(-a.x, -a.y, a.z),
		center + Vector3(-a.x, a.y, -a.z), center + Vector3(a.x, a.y, -a.z),
		center + Vector3(a.x, a.y, a.z), center + Vector3(-a.x, a.y, a.z),
	])
	_prism_faces(pts, center, material)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		_body(id, shape, center)


func ramp(id: String, start: Vector3, end: Vector3, width: float, material: StringName, ground_fill: bool = false, thickness: float = 0.35) -> void:
	var forward := Vector3(end.x - start.x, 0, end.z - start.z).normalized()
	var side := Vector3(-forward.z, 0, forward.x) * width * 0.5
	var low_y := start.y - thickness
	var high_y := low_y if ground_fill else end.y - thickness
	var pts := PackedVector3Array([
		Vector3(start.x, low_y, start.z) - side, Vector3(start.x, low_y, start.z) + side,
		Vector3(end.x, high_y, end.z) + side, Vector3(end.x, high_y, end.z) - side,
		start - side, start + side, end + side, end - side,
	])
	var center := Vector3.ZERO
	for point in pts:
		center += point / float(pts.size())
	_prism_faces(pts, center, material)
	var shape := ConvexPolygonShape3D.new()
	var local_points := PackedVector3Array()
	for point in pts:
		local_points.append(point - center)
	shape.points = local_points
	_body(id, shape, center)


func cylinder(id: String, center: Vector3, radius: float, height: float, material: StringName, solid: bool = true, sides: int = 8) -> void:
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for i in range(sides):
		var angle := TAU * float(i) / float(sides)
		var offset := Vector3(cos(angle) * radius, 0, sin(angle) * radius)
		bottom.append(center + offset - Vector3.UP * height * 0.5)
		top.append(center + offset + Vector3.UP * height * 0.5)
	_face(bottom, center, material)
	_face(top, center, material)
	for i in range(sides):
		var j := (i + 1) % sides
		_face(PackedVector3Array([bottom[i], bottom[j], top[j], top[i]]), center, material)
	if solid:
		var shape := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for p in bottom:
			points.append(p - center)
		for p in top:
			points.append(p - center)
		shape.points = points
		_body(id, shape, center)


func _prism_faces(pts: PackedVector3Array, center: Vector3, material: StringName) -> void:
	for indices: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]:
		var face := PackedVector3Array()
		for index: int in indices:
			face.append(pts[index])
		_face(face, center, material)


func _face(pts: PackedVector3Array, center: Vector3, material: StringName) -> void:
	var normal := (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
	if normal.is_zero_approx():
		return
	if normal.dot(pts[0] - center) < 0:
		pts.reverse()
		normal = -normal
	var u := (pts[1] - pts[0]).normalized()
	var v := normal.cross(u).normalized()
	if not surfaces.has(material):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(materials[material])
		surfaces[material] = surface
	var st: SurfaceTool = surfaces[material]
	# Godot's front face is clockwise; normals point out of the solid.
	for i in range(1, pts.size() - 1):
		for j in [0, i + 1, i]:
			var p := pts[j]
			st.set_normal(normal)
			st.set_uv(Vector2(p.dot(u), p.dot(v)) / TILE_METERS)
			st.add_vertex(p)
		triangle_count += 1


func _body(id: String, shape: Shape3D, center: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "%s_%03d" % [id, solid_count]
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
	solid_count += 1


func finish() -> void:
	for material: StringName in surfaces:
		var node := MeshInstance3D.new()
		node.name = "Batch_" + String(material)
		node.mesh = surfaces[material].commit()
		node.layers = 1
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	surfaces.clear()
