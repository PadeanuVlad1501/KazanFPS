class_name KazanOperatorVisual
extends Node3D
## Original six-joint rigid low-poly human model. Animation is visual only.
## Vertex-colored boxes are batched into one mesh per joint (no skeleton/shaders).

enum Pose { IDLE, WALK, RUN, CROUCH, SLIDE, AIR }
var pose: Pose = Pose.IDLE
var phase: float = 0.0
var torso: Node3D
var helmet: Node3D
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var hips: Node3D
var mesh_material: StandardMaterial3D
var body_mask: int

func build(color: Color, slot: int) -> void:
	body_mask = 1 << slot
	mesh_material = StandardMaterial3D.new()
	mesh_material.vertex_color_use_as_albedo = true
	mesh_material.roughness = 1.0
	var armor := color
	var accent := color.lightened(0.28)
	var cloth := Color(0.12, 0.15, 0.18)
	var metal := Color(0.23, 0.27, 0.30)
	var visor := Color(0.09, 0.16, 0.20)
	var glass := Color(0.49, 0.78, 0.81)

	hips = _joint(self, "Hips", Vector3(0, 0.82, 0))
	torso = _joint(hips, "Torso", Vector3.ZERO)
	_mesh(torso, [
		[Vector3(0, 0.08, 0), Vector3(0.43, 0.24, 0.32), cloth],
		[Vector3(0, 0.36, 0), Vector3(0.50, 0.43, 0.37), armor],
		[Vector3(0, 0.40, -0.19), Vector3(0.43, 0.27, 0.07), metal],
		[Vector3(0, 0.50, -0.235), Vector3(0.30, 0.07, 0.035), accent],
		[Vector3(0, 0.11, -0.17), Vector3(0.41, 0.085, 0.08), metal],
		[Vector3(0, 0.34, 0.22), Vector3(0.33, 0.33, 0.13), metal],
		[Vector3(0, 0.38, 0.30), Vector3(0.21, 0.09, 0.03), accent],
	])
	helmet = _joint(torso, "Helmet", Vector3(0, 0.60, 0))
	_mesh(helmet, [
		[Vector3(0, 0.15, 0), Vector3(0.37, 0.32, 0.34), cloth],
		[Vector3(0, 0.26, 0.02), Vector3(0.40, 0.17, 0.36), armor],
		[Vector3(0, 0.16, -0.17), Vector3(0.34, 0.14, 0.06), visor],
		[Vector3(0, 0.18, -0.207), Vector3(0.25, 0.045, 0.02), glass],
		[Vector3(0, 0.04, -0.10), Vector3(0.29, 0.09, 0.22), metal],
	])
	for side in [-1, 1]:
		var arm := _joint(torso, "ArmL" if side < 0 else "ArmR", Vector3(side * 0.32, 0.49, 0))
		arms.append(arm)
		_mesh(arm, [
			[Vector3(0, -0.10, 0), Vector3(0.19, 0.26, 0.22), armor],
			[Vector3(0, -0.015, 0), Vector3(0.23, 0.15, 0.25), accent],
			[Vector3(0, -0.31, -0.02), Vector3(0.16, 0.20, 0.17), metal],
			[Vector3(0, -0.43, -0.035), Vector3(0.145, 0.12, 0.16), cloth],
		])
		var leg := _joint(hips, "LegL" if side < 0 else "LegR", Vector3(side * 0.14, 0, 0))
		legs.append(leg)
		_mesh(leg, [
			[Vector3(0, -0.19, 0), Vector3(0.23, 0.38, 0.27), cloth],
			[Vector3(0, -0.36, -0.12), Vector3(0.19, 0.16, 0.075), armor],
			[Vector3(0, -0.55, 0), Vector3(0.19, 0.32, 0.23), metal],
			[Vector3(0, -0.74, -0.065), Vector3(0.23, 0.15, 0.36), cloth],
		])
	reset_pose()

func _joint(parent: Node3D, label: String, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.name = label
	joint.position = at
	parent.add_child(joint)
	return joint

func _mesh(parent: Node3D, pieces: Array) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in pieces:
		var box := BoxMesh.new()
		box.size = piece[1]
		var arrays := box.get_mesh_arrays()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for index in indices:
			surface.set_color(piece[2])
			surface.set_normal(normals[index])
			surface.add_vertex(points[index] + Vector3(piece[0]))
	var instance := MeshInstance3D.new()
	instance.mesh = surface.commit()
	instance.material_override = mesh_material
	instance.layers = body_mask
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

func reset_pose() -> void:
	pose = Pose.IDLE
	phase = 0.0
	torso.rotation = Vector3.ZERO
	helmet.rotation = Vector3.ZERO
	for joint in arms + legs:
		joint.rotation = Vector3.ZERO
	for arm in arms:
		arm.rotation.x = 0.32

func animate(delta: float, local_velocity: Vector3, grounded: bool, crouched: bool, sliding: bool, walk_cap: float) -> void:
	var speed := Vector2(local_velocity.x, local_velocity.z).length()
	pose = Pose.SLIDE if sliding else (Pose.AIR if not grounded else (Pose.CROUCH if crouched else (Pose.RUN if speed > walk_cap * 1.08 else (Pose.WALK if speed > 0.25 else Pose.IDLE))))
	var weight := 1.0 - exp(-delta * 20.0)
	var leg_left := 0.0
	var leg_right := 0.0
	var arm_left := 0.38
	var arm_right := 0.38
	var lean := 0.0
	var strafe := clampf(local_velocity.x / maxf(walk_cap, 0.1), -1.0, 1.0)
	if pose == Pose.SLIDE:
		leg_left = 1.05
		leg_right = 0.65
		arm_left = 0.9
		arm_right = 0.75
		lean = 0.25
	elif pose == Pose.AIR:
		leg_left = 0.42
		leg_right = -0.22
		arm_left = 0.65
		arm_right = 0.55
	elif speed > 0.25:
		phase = fmod(phase + delta * clampf(speed * 1.45, 3.0, 14.0), TAU)
		var swing := sin(phase) * clampf(speed / maxf(walk_cap, 0.1), 0.0, 1.2) * (0.50 if pose != Pose.CROUCH else 0.30)
		if local_velocity.z > 0.1:
			swing = -swing
		leg_left = swing
		leg_right = -swing
		arm_left -= swing * 0.65
		arm_right += swing * 0.65
		lean = -0.17 if pose == Pose.RUN else -0.09
	if pose == Pose.CROUCH:
		lean -= 0.16
	torso.rotation.x = lerp_angle(torso.rotation.x, lean, weight)
	torso.rotation.z = lerp_angle(torso.rotation.z, -strafe * 0.08, weight)
	helmet.rotation.x = lerp_angle(helmet.rotation.x, -lean * 0.7, weight)
	legs[0].rotation.x = lerp_angle(legs[0].rotation.x, leg_left, weight)
	legs[1].rotation.x = lerp_angle(legs[1].rotation.x, leg_right, weight)
	arms[0].rotation.x = lerp_angle(arms[0].rotation.x, arm_left, weight)
	arms[1].rotation.x = lerp_angle(arms[1].rotation.x, arm_right, weight)
