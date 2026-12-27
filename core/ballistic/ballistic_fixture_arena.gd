class_name BallisticFixtureArena
extends Node3D
## TEMPORARY Ballistic test fixture — NOT a production map (Ballistic District
## is owned by the large-maps PR). Original geometric blockout that follows the
## shared map contract exactly, so the same SceneArenaHost code path that will
## read Ballistic District is exercised in tests and the lobby.
##
## Layout (~52 x 36 m): team 1 base west, team 2 base east, each with a buy zone
## and four spawns; central neutral courtyard with four NPC spawns; north and
## south flank lanes behind runnable divider walls.

const WIDTH: float = 52.0
const DEPTH: float = 36.0
const WALL_HEIGHT: float = 6.0
var nav_region: NavigationRegion3D
var _materials: Dictionary[String, StandardMaterial3D] = {}


func _ready() -> void:
	nav_region = NavigationRegion3D.new()
	nav_region.name = "NavigationRegion3D"
	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = 1
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 1.5
	nav_mesh.agent_max_climb = 0.25
	nav_region.navigation_mesh = nav_mesh
	add_child(nav_region)
	_build_geometry()
	_build_markers()
	_build_lighting()
	nav_region.bake_navigation_mesh(false)


func _mat(key: String, color: Color) -> StandardMaterial3D:
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 1.0
		_materials[key] = mat
	return _materials[key]


func _box(label: String, at: Vector3, size: Vector3, material: Material, runnable: bool = false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.position = at
	body.collision_layer = 1
	body.collision_mask = 0
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	body.add_child(visual)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	if runnable:
		body.add_to_group(&"ballistic_wallrun_surface", true)
	nav_region.add_child(body)
	return body


func _build_geometry() -> void:
	var ground := _mat("ground", Color(0.20, 0.22, 0.25))
	var wall := _mat("wall", Color(0.36, 0.38, 0.42))
	var team_one := _mat("team1", Color(0.22, 0.45, 0.70))
	var team_two := _mat("team2", Color(0.72, 0.32, 0.24))
	var courtyard := _mat("courtyard", Color(0.62, 0.52, 0.30))
	var cover := _mat("cover", Color(0.45, 0.40, 0.33))
	_box("Floor", Vector3(0, -0.5, 0), Vector3(WIDTH, 1, DEPTH), ground)
	_box("NorthWall", Vector3(0, WALL_HEIGHT / 2, -DEPTH / 2), Vector3(WIDTH, WALL_HEIGHT, 0.6), wall, true)
	_box("SouthWall", Vector3(0, WALL_HEIGHT / 2, DEPTH / 2), Vector3(WIDTH, WALL_HEIGHT, 0.6), wall, true)
	_box("WestWall", Vector3(-WIDTH / 2, WALL_HEIGHT / 2, 0), Vector3(0.6, WALL_HEIGHT, DEPTH), wall)
	_box("EastWall", Vector3(WIDTH / 2, WALL_HEIGHT / 2, 0), Vector3(0.6, WALL_HEIGHT, DEPTH), wall)
	# Base facades with a 6 m central doorway; flanks stay open past |z| > 10.
	for side in [-1, 1]:
		var tint := team_one if side < 0 else team_two
		for z in [-6.5, 6.5]:
			_box("BaseFacade", Vector3(side * 17.0, 1.75, z), Vector3(0.6, 3.5, 7.0), tint)
		_box("BaseFloorStripe", Vector3(side * 21.5, 0.01, 0), Vector3(8.0, 0.02, 14.0), tint)
	# Flank divider walls (runnable) separate the courtyard from north/south lanes.
	for z in [-9.0, 9.0]:
		_box("FlankDivider", Vector3(0, 2.0, z), Vector3(22.0, 4.0, 0.6), wall, true)
	# Central neutral courtyard: low cover, a readable plaza tint.
	_box("CourtyardPlaza", Vector3(0, 0.01, 0), Vector3(16.0, 0.02, 14.0), courtyard)
	_box("CourtyardCoverNorth", Vector3(0, 0.6, -4.8), Vector3(3.0, 1.2, 1.0), cover)
	_box("CourtyardCoverSouth", Vector3(0, 0.6, 4.8), Vector3(3.0, 1.2, 1.0), cover)
	_box("CourtyardCoverWest", Vector3(-7.0, 0.6, 0), Vector3(1.0, 1.2, 3.0), cover)
	_box("CourtyardCoverEast", Vector3(7.0, 0.6, 0), Vector3(1.0, 1.2, 3.0), cover)
	# Flank lane crates.
	for x in [-7.0, 7.0]:
		for z in [-13.5, 13.5]:
			_box("FlankCrate", Vector3(x, 0.75, z), Vector3(1.5, 1.5, 1.5), cover)


func _marker(label: String, group: StringName, at: Vector3, face: Vector3) -> void:
	var marker := Marker3D.new()
	marker.name = label
	add_child(marker)
	var flat := Vector3(face.x, 0.0, face.z)
	marker.global_transform = Transform3D(Basis.looking_at(flat.normalized(), Vector3.UP) if flat.length() > 0.01 else Basis.IDENTITY, at)
	marker.add_to_group(group, true)


func _zone(label: String, group: StringName, at: Vector3, size: Vector3) -> void:
	var area := Area3D.new()
	area.name = label
	# Layer 0: never intercepts rays/projectiles that collide with areas.
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = false
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	area.add_child(collision)
	add_child(area)
	area.global_position = at
	area.add_to_group(group, true)


func _build_markers() -> void:
	for i in 4:
		var z := -3.0 + 2.0 * i
		_marker("Team1Spawn%d" % (i + 1), &"ballistic_team_1_spawn", Vector3(-22.5, 0.08, z), Vector3.RIGHT)
		_marker("Team2Spawn%d" % (i + 1), &"ballistic_team_2_spawn", Vector3(22.5, 0.08, z), Vector3.LEFT)
	_zone("Team1BuyZone", &"ballistic_team_1_buy", Vector3(-21.5, 2.0, 0), Vector3(8.0, 4.0, 14.0))
	_zone("Team2BuyZone", &"ballistic_team_2_buy", Vector3(21.5, 2.0, 0), Vector3(8.0, 4.0, 14.0))
	_zone("NeutralZone", &"ballistic_neutral_zone", Vector3(0, 2.0, 0), Vector3(16.0, 4.0, 14.0))
	var neutral := [Vector3(-4, 0.1, -2.5), Vector3(4, 0.1, -2.5), Vector3(-4, 0.1, 2.5), Vector3(4, 0.1, 2.5)]
	for i in neutral.size():
		_marker("NeutralSpawn%d" % (i + 1), &"ballistic_neutral_spawn", neutral[i], -neutral[i])


func _build_lighting() -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.09, 0.11, 0.15)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.78, 0.82, 0.9)
	environment.ambient_light_energy = 0.8
	env.environment = environment
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	light.light_energy = 1.2
	light.shadow_enabled = false
	add_child(light)
