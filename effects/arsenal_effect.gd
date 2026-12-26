class_name ArsenalEffect
extends Node3D
## Short unlit world-space effects, independent of any camera. No collision or damage.

const LIMIT: int = 64
const GROUP: StringName = &"arsenal_ephemeral_vfx"
var remaining: float = 0.15


static func material(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _spawn(parent: Node3D, point: Vector3, duration: float) -> ArsenalEffect:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	if parent.get_tree().get_nodes_in_group(GROUP).size() >= LIMIT:
		return null
	var effect := ArsenalEffect.new()
	effect.remaining = duration
	effect.add_to_group(GROUP)
	parent.add_child(effect)
	effect.global_position = point
	return effect


static func _mesh(parent: Node3D, mesh: Mesh, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material(tint)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func tracer(parent: Node3D, start: Vector3, end: Vector3, tint: Color) -> void:
	var length := start.distance_to(end)
	if length < 0.05:
		return
	var effect := _spawn(parent, (start + end) * 0.5, 0.055)
	if effect == null:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.025, 0.025, length)
	_mesh(effect, mesh, tint)
	var up := Vector3.UP if absf((end - start).normalized().dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	effect.look_at(end, up)


static func burst(parent: Node3D, point: Vector3, tint: Color, duration: float) -> void:
	var effect := _spawn(parent, point, duration)
	if effect == null:
		return
	var mesh := SphereMesh.new()
	mesh.radius = 0.11
	mesh.height = 0.22
	mesh.radial_segments = 6
	mesh.rings = 2
	_mesh(effect, mesh, tint)


static func sweep(parent: Node3D, origin: Vector3, forward: Vector3, distance: float, angle: float, tint: Color) -> void:
	var effect := _spawn(parent, origin, 0.13)
	if effect == null:
		return
	var up := Vector3.UP if absf(forward.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	effect.look_at(origin + forward, up)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material(tint))
	# Short, thin crescent anchored to aim, not a second collision volume.
	var radius := minf(distance, 2.4)
	for i in range(12):
		var a := deg_to_rad(-angle / 2.0 + angle * i / 12.0)
		var b := deg_to_rad(-angle / 2.0 + angle * (i + 1) / 12.0)
		var outer_a := Vector3(sin(a), -0.17, -cos(a)) * radius
		var outer_b := Vector3(sin(b), -0.17, -cos(b)) * radius
		var inner_a := outer_a * 0.91
		var inner_b := outer_b * 0.91
		for vertex in [outer_a, inner_a, outer_b, outer_b, inner_a, inner_b]:
			mesh.surface_add_vertex(vertex)
	mesh.surface_end()
	_mesh(effect, mesh, tint)


func _physics_process(delta: float) -> void:
	remaining -= delta
	if remaining <= 0.0:
		queue_free()
