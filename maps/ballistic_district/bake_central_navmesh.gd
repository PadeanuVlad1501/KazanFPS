extends SceneTree
## Headless NavMesh baker for Ballistic District's Central Neutral NPC Courtyard.
## Run: godot --headless --path . --script res://maps/ballistic_district/bake_central_navmesh.gd

const OUTPUT_PATH := "res://maps/ballistic_district/central_navmesh.tres"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene := load("res://maps/ballistic_district.tscn") as PackedScene
	if scene == null:
		printerr("FAIL: could not load ballistic_district.tscn")
		quit(1)
		return
	var arena := scene.instantiate() as BallisticDistrictArena
	root.add_child(arena)
	await physics_frame
	await process_frame

	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = 1
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nav_mesh.agent_radius = 0.5
	nav_mesh.agent_height = 1.8
	nav_mesh.agent_max_climb = 0.4
	nav_mesh.agent_max_slope = 35.0
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.2
	# Constrain baking cleanly to the Central Neutral NPC Courtyard footprint.
	nav_mesh.filter_baking_aabb = AABB(Vector3(-15.2, -0.5, -14.2), Vector3(30.4, 4.0, 28.4))

	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationMeshGenerator.parse_source_geometry_data(nav_mesh, source, arena.geometry)
	NavigationMeshGenerator.bake_from_source_geometry_data(nav_mesh, source)

	var verts := nav_mesh.get_vertices().size()
	var polys := nav_mesh.get_polygon_count()
	print("BAKED CENTRAL NAVMESH: vertices=", verts, " polygons=", polys)
	if verts == 0 or polys == 0:
		printerr("FAIL: baked NavigationMesh is empty!")
		arena.queue_free()
		quit(1)
		return

	var err := ResourceSaver.save(nav_mesh, OUTPUT_PATH)
	if err != OK:
		printerr("FAIL: ResourceSaver.save error ", err)
		arena.queue_free()
		quit(1)
		return

	print("SAVED: ", OUTPUT_PATH)
	arena.queue_free()
	await process_frame
	quit(0)
