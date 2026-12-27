class_name LargeMapGeometry
extends Node3D
## Batched static low-poly geometry builder for large maps.
## Combines static opaque visuals into one MeshInstance3D per shared material
## while authoring aligned primitive StaticBody3D colliders (Box/ConvexPolygon)
## on world collision layer 1. Never creates concave trimesh colliders.

var materials: Dictionary[StringName, StandardMaterial3D] = {}
var surfaces: Dictionary[StringName, SurfaceTool] = {}
var solid_count: int = 0
var triangle_count: int = 0
var batch_count: int = 0
var wallrun_bodies: Array[StaticBody3D] = []
const TILE_METERS: float = 2.8


func begin(palette_materials: Dictionary[StringName, StandardMaterial3D]) -> void:
	materials = palette_materials
	surfaces.clear()
	solid_count = 0
	triangle_count = 0
	batch_count = 0
	wallrun_bodies.clear()


func box(
	id: String,
	center: Vector3,
	size: Vector3,
	material: StringName,
	solid: bool = true,
	extra_groups: Array[StringName] = []
) -> StaticBody3D:
	var half := size * 0.5
	var pts := PackedVector3Array([
		center + Vector3(-half.x, -half.y, -half.z),
		center + Vector3(half.x, -half.y, -half.z),
		center + Vector3(half.x, -half.y, half.z),
		center + Vector3(-half.x, -half.y, half.z),
		center + Vector3(-half.x, half.y, -half.z),
		center + Vector3(half.x, half.y, -half.z),
		center + Vector3(half.x, half.y, half.z),
		center + Vector3(-half.x, half.y, half.z),
	])
	_prism_faces(pts, center, material)
	if not solid:
		return null
	var shape := BoxShape3D.new()
	shape.size = size
	return _body(id, shape, center, extra_groups)


func collider_only_box(
	id: String,
	center: Vector3,
	size: Vector3,
	extra_groups: Array[StringName] = []
) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return _body(id, shape, center, extra_groups)


func ramp(
	id: String,
	start: Vector3,
	end: Vector3,
	width: float,
	material: StringName,
	ground_fill: bool = true,
	thickness: float = 0.35,
	extra_groups: Array[StringName] = []
) -> StaticBody3D:
	var forward := Vector3(end.x - start.x, 0.0, end.z - start.z).normalized()
	var side := Vector3(-forward.z, 0.0, forward.x) * (width * 0.5)
	var low_y := start.y - thickness
	var high_y := low_y if ground_fill else end.y - thickness
	var pts := PackedVector3Array([
		Vector3(start.x, low_y, start.z) - side,
		Vector3(start.x, low_y, start.z) + side,
		Vector3(end.x, high_y, end.z) + side,
		Vector3(end.x, high_y, end.z) - side,
		start - side,
		start + side,
		end + side,
		end - side,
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
	return _body(id, shape, center, extra_groups)


func cylinder(
	id: String,
	center: Vector3,
	radius: float,
	height: float,
	material: StringName,
	solid: bool = true,
	sides: int = 10
) -> StaticBody3D:
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for i in range(sides):
		var angle := TAU * float(i) / float(sides)
		var offset := Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		bottom.append(center + offset - Vector3.UP * (height * 0.5))
		top.append(center + offset + Vector3.UP * (height * 0.5))
	_face(bottom, center, material)
	_face(top, center, material)
	for i in range(sides):
		var j := (i + 1) % sides
		_face(PackedVector3Array([bottom[i], bottom[j], top[j], top[i]]), center, material)
	if not solid:
		return null
	var shape := ConvexPolygonShape3D.new()
	var local_points := PackedVector3Array()
	for p in bottom:
		local_points.append(p - center)
	for p in top:
		local_points.append(p - center)
	shape.points = local_points
	return _body(id, shape, center, [])


func gable_roof(
	id: String,
	center_base: Vector3,
	span_x: float,
	span_z: float,
	ridge_height: float,
	material: StringName,
	solid: bool = false
) -> StaticBody3D:
	## Low-poly pitched warehouse roof running along X with ridge centered in Z.
	var hx := span_x * 0.5
	var hz := span_z * 0.5
	var p0 := center_base + Vector3(-hx, 0.0, -hz)
	var p1 := center_base + Vector3(hx, 0.0, -hz)
	var p2 := center_base + Vector3(hx, 0.0, hz)
	var p3 := center_base + Vector3(-hx, 0.0, hz)
	var r0 := center_base + Vector3(-hx, ridge_height, 0.0)
	var r1 := center_base + Vector3(hx, ridge_height, 0.0)
	var center := center_base + Vector3(0.0, ridge_height * 0.35, 0.0)
	_face(PackedVector3Array([p0, p1, p2, p3]), center, material)
	_face(PackedVector3Array([p0, p1, r1, r0]), center, material)
	_face(PackedVector3Array([p2, p3, r0, r1]), center, material)
	_face(PackedVector3Array([p0, p3, r0]), center, material)
	_face(PackedVector3Array([p1, p2, r1]), center, material)
	if not solid:
		return null
	var shape := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array([p0, p1, p2, p3, r0, r1])
	var local_points := PackedVector3Array()
	for p in pts:
		local_points.append(p - center)
	shape.points = local_points
	return _body(id, shape, center, [])


func _prism_faces(pts: PackedVector3Array, center: Vector3, material: StringName) -> void:
	for indices: Array in [
		[0, 1, 2, 3],
		[4, 5, 6, 7],
		[0, 4, 5, 1],
		[1, 5, 6, 2],
		[2, 6, 7, 3],
		[3, 7, 4, 0],
	]:
		var face := PackedVector3Array()
		for index: int in indices:
			face.append(pts[index])
		_face(face, center, material)


func _face(pts: PackedVector3Array, center: Vector3, material: StringName) -> void:
	var verts := pts.duplicate()
	var normal := (verts[1] - verts[0]).cross(verts[2] - verts[0]).normalized()
	if normal.is_zero_approx():
		return
	if normal.dot(verts[0] - center) < 0.0:
		verts.reverse()
		normal = -normal
	var u := (verts[1] - verts[0]).normalized()
	var v := normal.cross(u).normalized()
	if not surfaces.has(material):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(materials[material])
		surfaces[material] = surface
	var st: SurfaceTool = surfaces[material]
	for i in range(1, verts.size() - 1):
		for j in [0, i + 1, i]:
			var p := verts[j]
			st.set_normal(normal)
			st.set_uv(Vector2(p.dot(u), p.dot(v)) / TILE_METERS)
			st.add_vertex(p)
		triangle_count += 1


func _body(
	id: String,
	shape: Shape3D,
	center: Vector3,
	extra_groups: Array[StringName]
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "%s_%03d" % [id, solid_count]
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	for group_name in extra_groups:
		body.add_to_group(group_name)
		if group_name == &"ballistic_wallrun_surface":
			wallrun_bodies.append(body)
	add_child(body)
	solid_count += 1
	return body


func finish() -> void:
	batch_count = 0
	for material: StringName in surfaces:
		var node := MeshInstance3D.new()
		node.name = "Batch_" + String(material)
		node.mesh = surfaces[material].commit()
		node.layers = 1
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		batch_count += 1
	surfaces.clear()
