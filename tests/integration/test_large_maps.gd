extends RefCounted
## Synchronous structural, contract, and rendering-budget checks for Freight District
## and Ballistic District. Automatically discovered by res://tests/run_all.gd.
## Real physics, navigation, sightline, and traversal checks live in
## res://tests/maps/run_large_maps_physics.gd.

var checks: int = 0
var failures: Array[String] = []


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func run(tree: SceneTree) -> Dictionary:
	_check_freight_district(tree)
	_check_ballistic_district(tree)
	return {"checks": checks, "failures": failures}


func _check_freight_district(tree: SceneTree) -> void:
	var scene := load("res://maps/freight_district.tscn") as PackedScene
	_check(scene != null, "Freight District scene loads from res://maps/freight_district.tscn")
	if scene == null:
		return
	var arena := scene.instantiate() as FreightDistrictArena
	_check(arena != null, "Freight District instantiates as FreightDistrictArena")
	if arena == null:
		return
	tree.root.add_child(arena)

	_check(arena.WIDTH == 100.0 and arena.DEPTH == 84.0, "Freight District footprint is 100 x 84 m (substantially larger than Foundry 60 x 45 m)")
	_check(arena.spawn_points.size() == 16 and arena.spawn_teams.size() == 16 and arena.markers.size() == 16, "Freight District has 16 spawn points, team entries, and Marker3D nodes")
	_check(arena.spawn_teams.count(1) == 8 and arena.spawn_teams.count(2) == 8, "Freight District has balanced 8/8 team spawns")
	_check(arena.routes.size() >= 12 and arena.spawn_routes.size() == 16, "Freight District authors routes for all lanes and spawns")

	for i in range(arena.spawn_points.size()):
		var pt := arena.spawn_points[i]
		var m := arena.markers[i]
		_check(pt.is_equal_approx(m.global_transform), "Freight spawn %d matches Marker3D transform" % i)
		_check(absf(pt.origin.x) < 48.0 and absf(pt.origin.z) < 40.0 and pt.basis.is_conformal(), "Freight spawn %d inside perimeter with valid basis" % i)
		for j in range(i):
			_check(pt.origin.distance_to(arena.spawn_points[j].origin) >= 6.0, "Freight spawns %d and %d well separated" % [i, j])

	_check_geometry_and_render_budget("Freight District", arena, arena.geometry, 260, 14, 12000, 5)
	arena.free()


func _check_ballistic_district(tree: SceneTree) -> void:
	var scene := load("res://maps/ballistic_district.tscn") as PackedScene
	_check(scene != null, "Ballistic District scene loads from res://maps/ballistic_district.tscn")
	if scene == null:
		return
	var arena := scene.instantiate() as BallisticDistrictArena
	_check(arena != null, "Ballistic District instantiates as BallisticDistrictArena")
	if arena == null:
		return
	tree.root.add_child(arena)

	_check(arena.WIDTH == 90.0 and arena.DEPTH == 74.0, "Ballistic District footprint is 90 x 74 m")
	_check(arena.spawn_points.size() == 8 and arena.spawn_teams.size() == 8, "Ballistic District exposes standard spawn_points/spawn_teams for 8 team spawns")
	_check(arena.spawn_teams.count(1) == 4 and arena.spawn_teams.count(2) == 4, "Ballistic District exposes 4 Team 1 and 4 Team 2 spawns")

	# Shared integration contract groups with Opus
	var t1_spawns := tree.get_nodes_in_group(&"ballistic_team_1_spawn")
	var t2_spawns := tree.get_nodes_in_group(&"ballistic_team_2_spawn")
	var neutral_spawns := tree.get_nodes_in_group(&"ballistic_neutral_spawn")
	var t1_buy := tree.get_nodes_in_group(&"ballistic_team_1_buy")
	var t2_buy := tree.get_nodes_in_group(&"ballistic_team_2_buy")
	var neutral_zones := tree.get_nodes_in_group(&"ballistic_neutral_zone")
	var wallruns := tree.get_nodes_in_group(&"ballistic_wallrun_surface")

	_check(t1_spawns.size() >= 4, "Ballistic exposes >= 4 ballistic_team_1_spawn markers (got %d)" % t1_spawns.size())
	_check(t2_spawns.size() >= 4, "Ballistic exposes >= 4 ballistic_team_2_spawn markers (got %d)" % t2_spawns.size())
	_check(neutral_spawns.size() >= 4, "Ballistic exposes >= 4 ballistic_neutral_spawn markers (got %d)" % neutral_spawns.size())
	_check(t1_buy.size() == 1 and t1_buy[0] is Area3D, "Ballistic exposes Area3D in group ballistic_team_1_buy")
	_check(t2_buy.size() == 1 and t2_buy[0] is Area3D, "Ballistic exposes Area3D in group ballistic_team_2_buy")
	_check(neutral_zones.size() == 1 and neutral_zones[0] is Area3D, "Ballistic exposes Area3D in group ballistic_neutral_zone")
	_check(wallruns.size() >= 6, "Ballistic marks runnable walls in group ballistic_wallrun_surface (got %d)" % wallruns.size())

	for wb in wallruns:
		_check(wb is StaticBody3D and (wb as StaticBody3D).collision_layer == 1, "Wallrun surface %s is world StaticBody3D" % wb.name)

	# Verify team spawns sit cleanly inside their corresponding buy zone AABB
	if t1_buy.size() == 1 and t1_buy[0] is Area3D:
		for m in t1_spawns:
			_check(m is Node3D and _point_in_area_box(t1_buy[0] as Area3D, (m as Node3D).global_position), "Team 1 spawn %s inside ballistic_team_1_buy" % m.name)
	if t2_buy.size() == 1 and t2_buy[0] is Area3D:
		for m in t2_spawns:
			_check(m is Node3D and _point_in_area_box(t2_buy[0] as Area3D, (m as Node3D).global_position), "Team 2 spawn %s inside ballistic_team_2_buy" % m.name)
	if neutral_zones.size() == 1 and neutral_zones[0] is Area3D:
		for m in neutral_spawns:
			_check(m is Node3D and _point_in_area_box(neutral_zones[0] as Area3D, (m as Node3D).global_position), "Neutral spawn %s inside ballistic_neutral_zone" % m.name)

	# Verify baked NavigationRegion3D for central NPCs
	var nav_region := arena.get_node_or_null("CentralNavRegion") as NavigationRegion3D
	_check(nav_region != null, "Ballistic District contains CentralNavRegion NavigationRegion3D")
	if nav_region != null:
		_check(nav_region.navigation_mesh != null, "CentralNavRegion has a baked NavigationMesh resource")
		if nav_region.navigation_mesh != null:
			_check(nav_region.navigation_mesh.get_vertices().size() > 0 and nav_region.navigation_mesh.get_polygon_count() > 0, "Baked central NavigationMesh has valid vertices and polygons")

	# Verify fall recovery triggers exist
	var fall_root := arena.get_node_or_null("FallRecovery")
	_check(fall_root != null and fall_root.get_child_count() >= 2, "Ballistic District provides fall recovery Area3D triggers")

	_check_geometry_and_render_budget("Ballistic District", arena, arena.geometry, 260, 14, 12000, 4)
	arena.free()


func _point_in_area_box(area: Area3D, world_pos: Vector3) -> bool:
	for child in area.get_children():
		if child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
			var box := (child as CollisionShape3D).shape as BoxShape3D
			var local_pos := (child as CollisionShape3D).global_transform.affine_inverse() * world_pos
			var half := box.size * 0.5
			return absf(local_pos.x) <= half.x and absf(local_pos.y) <= half.y and absf(local_pos.z) <= half.z
	return false


func _check_geometry_and_render_budget(
	label: String,
	arena: Node3D,
	geo: LargeMapGeometry,
	max_solids: int,
	max_batches: int,
	max_triangles: int,
	max_lights: int
) -> void:
	var shapes := 0
	var batches := 0
	var layer_ok := true
	for node in geo.get_children():
		if node is StaticBody3D:
			shapes += 1
			var sb := node as StaticBody3D
			layer_ok = layer_ok and sb.collision_layer == 1 and sb.collision_mask == 0
			layer_ok = layer_ok and sb.get_child_count() == 1 and sb.get_child(0) is CollisionShape3D
		elif node is MeshInstance3D:
			batches += 1
			var mi := node as MeshInstance3D
			layer_ok = layer_ok and mi.layers == 1 and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_check(shapes == geo.solid_count and shapes <= max_solids, "%s solid count %d <= %d" % [label, shapes, max_solids])
	_check(batches == geo.batch_count and batches <= max_batches, "%s material batches %d <= %d" % [label, batches, max_batches])
	_check(layer_ok, "%s uses world-only collision/visual layers and shadowless batches" % label)
	_check(geo.triangle_count < max_triangles, "%s low-poly triangle count %d < %d" % [label, geo.triangle_count, max_triangles])

	for mat: StandardMaterial3D in geo.materials.values():
		if mat.albedo_texture != null:
			_check(
				mat.albedo_texture.get_width() == 64 and mat.albedo_texture.get_height() == 64 and mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS,
				"%s material %s uses original 64px nearest-filtered tile" % [label, mat.resource_name]
			)

	var lights := 0
	var env_ok := true
	for child in arena.get_children():
		if child is Light3D:
			lights += 1
			_check(not (child as Light3D).shadow_enabled, "%s light %s has shadows disabled" % [label, child.name])
		elif child is WorldEnvironment:
			var env := (child as WorldEnvironment).environment
			if env != null:
				env_ok = env_ok and not env.glow_enabled and not env.ssao_enabled and not env.sdfgi_enabled and not env.ssr_enabled and not env.volumetric_fog_enabled
	_check(lights <= max_lights, "%s uses limited lights (%d <= %d)" % [label, lights, max_lights])
	_check(env_ok, "%s disables heavy postprocessing (glow/SSAO/SDFGI/SSR/volumetric fog)" % label)
	print("MAP BUDGET [%s]: solids=%d batches=%d triangles=%d lights=%d" % [label, shapes, batches, geo.triangle_count, lights])
