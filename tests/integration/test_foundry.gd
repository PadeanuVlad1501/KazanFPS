extends RefCounted
## Synchronous map structure and budget checks; real collision tests are asynchronous.
var checks: int = 0
var failures: Array[String] = []


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func run(tree: SceneTree) -> Dictionary:
	var arena := (load("res://maps/foundry/foundry.tscn") as PackedScene).instantiate() as FoundryArena
	tree.root.add_child(arena)
	_check(arena is MatchArena, "Foundry implements the map-facing spawn interface")
	_check(FoundryArena.WIDTH == 60 and FoundryArena.DEPTH == 45, "60 by 45 m arena")
	_check(arena.spawn_points.size() == 16 and arena.spawn_teams.size() == 16 and arena.markers.size() == 16, "16 authored markers, teams, transforms")
	_check(arena.spawn_teams.count(1) == 8 and arena.spawn_teams.count(2) == 8, "Even team preference")
	_check(arena.spawn_routes.size() == 16 and arena.routes.size() >= 16, "Routes for every spawn and map circulation")
	for i in range(arena.spawn_points.size()):
		var point := arena.spawn_points[i]
		var marker := arena.markers[i]
		_check(point.is_equal_approx(marker.global_transform) and arena.spawn_teams[i] == marker.get_meta(&"team"), "Marker metadata matches spawn transform %d" % i)
		_check(absf(point.origin.x) < 29 and absf(point.origin.z) < 21 and point.basis.is_conformal(), "Spawn %d within shell and valid basis" % i)
		for j in range(i):
			_check(point.origin.distance_to(arena.spawn_points[j].origin) > 1.6, "Spawns %d/%d separated" % [i, j])
	var shapes := 0
	var batches := 0
	var layer_ok := true
	for node in arena.geometry.get_children():
		if node is StaticBody3D:
			shapes += 1
			layer_ok = layer_ok and node.collision_layer == 1 and node.collision_mask == 0
			layer_ok = layer_ok and node.get_child_count() == 1 and node.get_child(0) is CollisionShape3D
		elif node is MeshInstance3D:
			batches += 1
			layer_ok = layer_ok and node.layers == 1
	_check(shapes == arena.geometry.solid_count and shapes < 180, "Bounded simple solid count")
	_check(batches == arena.geometry.materials.size() and batches <= 12, "Opaque static meshes batched by shared materials")
	_check(layer_ok, "World-only visual and physics layer, one simple shape per solid")
	_check(arena.geometry.triangle_count < 8500, "Low-poly geometry: %d triangles" % arena.geometry.triangle_count)
	for mat: StandardMaterial3D in arena.geometry.materials.values():
		if mat.albedo_texture != null:
			_check(mat.albedo_texture.get_width() == 64 and mat.albedo_texture.get_height() == 64 and mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS, "Original 64px nearest-filtered tile")
	var lights := 0
	for child in arena.get_children():
		if child is Light3D:
			lights += 1
			_check(not child.shadow_enabled, "No expensive real-time map shadow")
	_check(lights == 5, "One directional and four bounded color lights")
	print("FOUNDRY GEOMETRY: solids=", shapes, " batches=", batches, " triangles=", arena.geometry.triangle_count, " lights=", lights)
	arena.free()
	var graybox := GrayboxArena.new()
	tree.root.add_child(graybox)
	_check(graybox is MatchArena and graybox.spawn_points.size() == 8 and graybox.spawn_teams.size() == 8, "Original graybox remains a selectable test fixture")
	graybox.free()
	_check(not MatchSettings.new().use_graybox_fixture and not MatchSettings.new().allow_placeholders, "Production defaults: Foundry and real weapon catalog")
	return {"checks": checks, "failures": failures}
