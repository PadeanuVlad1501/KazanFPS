class_name GrayboxArena
extends Node3D
## Temporary core test arena, NOT The Foundry. Original geometric blockout.
var spawn_points: Array[Transform3D] = []
var spawn_teams: Array[int] = []

func _ready() -> void:
	var floor_mat := _material(Color(0.17, 0.21, 0.24))
	var wall_mat := _material(Color(0.32, 0.37, 0.39))
	var cover_mat := _material(Color(0.48, 0.35, 0.20))
	_box(Vector3(0, -0.5, 0), Vector3(36, 1, 28), floor_mat)
	_box(Vector3(0, 2.5, -14), Vector3(36, 5, 0.6), wall_mat)
	_box(Vector3(0, 2.5, 14), Vector3(36, 5, 0.6), wall_mat)
	_box(Vector3(-18, 2.5, 0), Vector3(0.6, 5, 28), wall_mat)
	_box(Vector3(18, 2.5, 0), Vector3(0.6, 5, 28), wall_mat)
	_box(Vector3(0, 1.4, 0), Vector3(4, 2.8, 4), cover_mat)
	for x in [-9.0, 9.0]:
		for z in [-6.0, 6.0]:
			_box(Vector3(x, 0.85, z), Vector3(3.0, 1.7, 2.4), cover_mat)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.07, 0.10, 0.13)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.82, 0.9)
	environment.ambient_light_energy = 0.8
	env.environment = environment
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -35, 0)
	light.light_energy = 1.25
	light.shadow_enabled = false
	add_child(light)
	for x in [-14.0, 14.0]:
		for z in [-10.0, -3.0, 3.0, 10.0]:
			var pos := Vector3(x, 0.08, z)
			spawn_points.append(Transform3D(Basis.looking_at(Vector3(-x, 0.0, -z).normalized(), Vector3.UP), pos))
			spawn_teams.append(1 if x < 0 else 2)

func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	return mat

func _box(at: Vector3, size: Vector3, material: Material) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.collision_layer = 1
	body.collision_mask = 0
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	body.add_child(mesh)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)
