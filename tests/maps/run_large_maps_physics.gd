extends SceneTree
## Asynchronous physics, sightline, navigation, wallrun, fall-recovery, traversal,
## and 4-viewport shared-world regression suite for Freight District & Ballistic District.
## Run: godot --headless --path . --script res://tests/maps/run_large_maps_physics.gd

var checks: int = 0
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
		printerr("FAIL: ", message)


func _frames(num: int) -> void:
	for i in range(num):
		await physics_frame
		await process_frame


func _ray(world: World3D, from: Vector3, to: Vector3, mask: int = 1) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	return world.direct_space_state.intersect_ray(query)


func _has_floor(world: World3D, foot: Vector3) -> bool:
	var hit := _ray(world, foot + Vector3.UP * 0.45, foot - Vector3.UP * 0.36)
	if hit.is_empty():
		return false
	var pos: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	return absf(pos.y - foot.y) <= 0.10 and normal.y >= cos(deg_to_rad(30.0))


func _capsule_clear(world: World3D, foot: Vector3, rise: float = 0.12, mask: int = 1, exclude: Array[RID] = []) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = KazanPlayer.RADIUS
	shape.height = KazanPlayer.STAND_HEIGHT - 0.02
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * (KazanPlayer.STAND_HEIGHT * 0.5 + rise))
	query.collision_mask = mask
	query.exclude = exclude
	return world.direct_space_state.intersect_shape(query, 1).is_empty()


func _check_route(world: World3D, name: String, points: PackedVector3Array, out_samples: Dictionary) -> void:
	var ok := true
	var traversable := PackedVector3Array()
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var steps := maxi(1, ceili(a.distance_to(b) / 0.45))
		for step in range(steps + 1):
			var p := a.lerp(b, float(step) / float(steps))
			if not _has_floor(world, p) or not _capsule_clear(world, p):
				printerr("Route obstruction/unsupported floor [", name, "] at ", p)
				ok = false
				break
			traversable.append(p)
		if not ok:
			break
	if ok:
		out_samples[name] = traversable
	_check(ok, "Continuous walkable floor + capsule clearance: " + name)


func _connected(world: World3D, a: PackedVector3Array, b: PackedVector3Array) -> bool:
	for p in a:
		for q in b:
			if p.distance_squared_to(q) <= 0.55 * 0.55 and absf(p.y - q.y) < 0.18:
				var midpoint := (p + q) * 0.5
				if _has_floor(world, midpoint) and _capsule_clear(world, midpoint):
					return true
	return false


func _check_network(world: World3D, route_samples: Dictionary, seed_route: String, expected_count: int, label: String) -> void:
	var reachable: Array[String] = []
	var frontier: Array[String] = []
	if route_samples.has(seed_route):
		reachable.append(seed_route)
		frontier.append(seed_route)
	while not frontier.is_empty():
		var from: String = frontier.pop_back()
		for to: String in route_samples:
			if not reachable.has(to) and _connected(world, route_samples[from], route_samples[to]):
				reachable.append(to)
				frontier.append(to)
	var missing: Array[String] = []
	for name: String in route_samples:
		if not reachable.has(name):
			missing.append(name)
	_check(reachable.size() == expected_count, "%s: all %d routes & spawn exits form one connected walkable network (missing=%s)" % [label, expected_count, str(missing)])


func _run() -> void:
	await _test_freight_district()
	await _test_ballistic_district()
	print("LARGE MAPS PHYSICS SUITE: checks=", checks, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)


func _test_freight_district() -> void:
	var arena := (load("res://maps/freight_district.tscn") as PackedScene).instantiate() as FreightDistrictArena
	root.add_child(arena)
	await _frames(4)
	var world := arena.get_world_3d()

	# 1. Verify all 16 spawns: floor, capsule clearance, forward exit, and zero cross-team sightlines.
	var route_samples: Dictionary = {}
	for i in range(arena.spawn_points.size()):
		var tf := arena.spawn_points[i]
		var foot := tf.origin
		_check(_has_floor(world, foot - Vector3.UP * 0.08) and _capsule_clear(world, foot, 0.0), "Freight spawn %d has supporting floor and standing clearance" % i)
		var eye := foot + Vector3.UP * 1.52
		var forward := -tf.basis.z.normalized()
		_check(_ray(world, eye, eye + forward * 2.2).is_empty(), "Freight spawn %d faces a clear >=2.2m exit" % i)
		_check_route(world, "freight_spawn_%d" % i, arena.spawn_routes[i], route_samples)

	var los_violations := 0
	for i in range(arena.spawn_points.size()):
		if arena.spawn_teams[i] != 1:
			continue
		for j in range(arena.spawn_points.size()):
			if arena.spawn_teams[j] != 2:
				continue
			var a_eye := arena.spawn_points[i].origin + Vector3.UP * 1.52
			var b_eye := arena.spawn_points[j].origin + Vector3.UP * 1.52
			if _ray(world, a_eye, b_eye).is_empty():
				los_violations += 1
				printerr("Freight direct cross-team spawn LOS between %d and %d" % [i, j])
	_check(los_violations == 0, "Freight District has zero direct Team 1 <-> Team 2 spawn-to-spawn sightlines (64 pairs checked)")

	# 2. Verify all 3 lanes, interiors, walk-through boxcars, and elevated skybridges connect cleanly.
	for name: String in arena.routes:
		_check_route(world, name, arena.routes[name], route_samples)
	_check_network(world, route_samples, "center_street_main", arena.routes.size() + arena.spawn_routes.size(), "Freight District")

	# 3. Verify perimeter containment walls on all 4 sides.
	for probe in [
		[Vector3(0.0, 2.0, -40.0), Vector3(0.0, 2.0, -46.0)],
		[Vector3(0.0, 2.0, 40.0), Vector3(0.0, 2.0, 46.0)],
		[Vector3(-48.0, 2.0, 0.0), Vector3(-54.0, 2.0, 0.0)],
		[Vector3(48.0, 2.0, 0.0), Vector3(54.0, 2.0, 0.0)],
	]:
		_check(not _ray(world, probe[0], probe[1]).is_empty(), "Freight perimeter blocks escape ray %s -> %s" % [probe[0], probe[1]])

	# 4. Real KazanPlayer ramp climb + 4-viewport shared-world smoke test.
	var player := KazanPlayer.new()
	player.slot_id = 1
	player.settings = preload("res://player/movement_defaults.tres").duplicate() as MovementSettings
	arena.add_child(player)
	player.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT, Vector3.UP), Vector3(-14.5, 0.1, -17.5))
	await _frames(3)
	for _step in range(85):
		player.velocity.x = player.settings.sprint_speed
		player.velocity.z = 0.0
		player.velocity.y = -0.1 if player.is_on_floor() else player.velocity.y - player.settings.gravity * (1.0 / 60.0)
		player.move_and_slide()
		await physics_frame
	_check(player.global_position.y >= FreightDistrictArena.UPPER_Y - 0.15 and player.global_position.x > -5.5, "KazanPlayer climbs Freight Signal Gantry ramp smoothly to Y=%.2f" % player.global_position.y)

	await _test_four_shared_viewports(arena, [
		Vector3(-40.0, 4.0, -30.0),
		Vector3(40.0, 4.0, 30.0),
		Vector3(1.5, 5.2, 2.0),
		Vector3(-14.0, 5.2, 20.0),
	], "Freight District")

	arena.queue_free()
	await _frames(2)


func _test_ballistic_district() -> void:
	var arena := (load("res://maps/ballistic_district.tscn") as PackedScene).instantiate() as BallisticDistrictArena
	root.add_child(arena)
	await _frames(6)
	var world := arena.get_world_3d()

	# 1. Verify all Team 1, Team 2, and Neutral spawns have floor, standing clearance, clear exit.
	var route_samples: Dictionary = {}
	for i in range(arena.spawn_points.size()):
		var tf := arena.spawn_points[i]
		var foot := tf.origin
		_check(_has_floor(world, foot - Vector3.UP * 0.08) and _capsule_clear(world, foot, 0.0), "Ballistic team spawn %d has floor and standing clearance" % i)
		var eye := foot + Vector3.UP * 1.52
		var forward := -tf.basis.z.normalized()
		_check(_ray(world, eye, eye + forward * 2.2).is_empty(), "Ballistic team spawn %d faces clear >=2.2m exit" % i)
		_check_route(world, "ballistic_spawn_%d" % i, arena.spawn_routes[i], route_samples)

	for i in range(arena.neutral_markers.size()):
		var foot := arena.neutral_markers[i].global_position
		_check(_has_floor(world, foot - Vector3.UP * 0.08) and _capsule_clear(world, foot, 0.0), "Ballistic neutral spawn %d has floor and standing clearance" % i)

	# 2. Protected buy zones: zero Team1<->Team2 sightlines AND zero Team<->Neutral sightlines!
	var team_los := 0
	var neutral_los := 0
	for m1 in arena.team_1_markers:
		for m2 in arena.team_2_markers:
			if _ray(world, m1.global_position + Vector3.UP * 1.52, m2.global_position + Vector3.UP * 1.52).is_empty():
				team_los += 1
		for mn in arena.neutral_markers:
			if _ray(world, m1.global_position + Vector3.UP * 1.52, mn.global_position + Vector3.UP * 1.52).is_empty():
				neutral_los += 1
	for m2 in arena.team_2_markers:
		for mn in arena.neutral_markers:
			if _ray(world, m2.global_position + Vector3.UP * 1.52, mn.global_position + Vector3.UP * 1.52).is_empty():
				neutral_los += 1
	_check(team_los == 0, "Ballistic District has zero Team 1 <-> Team 2 direct spawn sightlines")
	_check(neutral_los == 0, "Ballistic District buy zones shield team spawns from central neutral NPCs")

	# 3. Flank routes avoid neutral NPC courtyard LOS along shop/market flank lanes.
	var flank_exposed := 0
	for flank_pt in [Vector3(-21.5, 1.55, -21.5), Vector3(21.5, 1.55, -21.5), Vector3(-21.5, 1.55, 21.5), Vector3(21.5, 1.55, 21.5), Vector3(0.0, 1.55, 29.0)]:
		for mn in arena.neutral_markers:
			if _ray(world, flank_pt, mn.global_position + Vector3.UP * 1.55).is_empty():
				flank_exposed += 1
	_check(flank_exposed == 0, "Ballistic North & South flank shops/alleys shield flankers from neutral courtyard NPCs")

	# 4. Verify baked NavigationRegion3D produces valid NavigationServer3D paths between ALL neutral spawns!
	var nav_map := world.navigation_map
	var nav_paths_ok := true
	var nav_pairs := 0
	for i in range(arena.neutral_markers.size()):
		for j in range(i + 1, arena.neutral_markers.size()):
			nav_pairs += 1
			var a := arena.neutral_markers[i].global_position
			var b := arena.neutral_markers[j].global_position
			var path := NavigationServer3D.map_get_path(nav_map, a, b, true)
			if path.size() < 2 or path[0].distance_to(a) > 1.2 or path[path.size() - 1].distance_to(b) > 1.2:
				nav_paths_ok = false
				printerr("Invalid central NavMesh path between neutral %d and %d: points=%d" % [i, j, path.size()])
			for wp in path:
				if absf(wp.x) > 15.5 or absf(wp.z) > 14.5:
					nav_paths_ok = false
					printerr("NavMesh path escaped central neutral zone at ", wp)
	_check(nav_paths_ok and nav_pairs == 15, "Baked central NavigationRegion3D routes cleanly across all %d neutral spawn pairs inside neutral zone" % nav_pairs)

	# 5. Verify all 8 wallrun surfaces are hittable from adjacent playable lanes at torso height!
	var wallruns := get_nodes_in_group(&"ballistic_wallrun_surface")
	var wallrun_hits := 0
	for wb_node in wallruns:
		var wb := wb_node as StaticBody3D
		var toward_center_z := 1.0 if wb.global_position.z < 0.0 else -1.0
		if absf(wb.global_position.z) < 20.0:
			# Courtyard outer flank panels face outward into North/South flanks.
			toward_center_z = -1.0 if wb.global_position.z < 0.0 else 1.0
		var probe_from := wb.global_position + Vector3(0.0, 0.0, toward_center_z * 2.5)
		var probe_to := wb.global_position - Vector3(0.0, 0.0, toward_center_z * 0.5)
		var hit := _ray(world, probe_from, probe_to)
		if not hit.is_empty() and hit.get("collider") == wb:
			wallrun_hits += 1
		else:
			printerr("Wallrun panel %s not cleanly hittable from lane %s -> %s" % [wb.name, probe_from, probe_to])
	_check(wallrun_hits == wallruns.size(), "All %d ballistic_wallrun_surface StaticBody3D panels are cleanly exposed & ray-hittable" % wallruns.size())

	# 6. Verify all routes & rooftop ramps form one connected walkable network without abilities.
	for name: String in arena.routes:
		_check_route(world, name, arena.routes[name], route_samples)
	_check_network(world, route_samples, "central_courtyard_ew", arena.routes.size() + arena.spawn_routes.size(), "Ballistic District")

	# 7. Verify perimeter skyline walls AND Y = 14.8m sky containment ceiling prevent ability escape.
	for probe in [
		[Vector3(0.0, 8.0, -34.0), Vector3(0.0, 8.0, -40.0)],
		[Vector3(0.0, 8.0, 34.0), Vector3(0.0, 8.0, 40.0)],
		[Vector3(-42.0, 8.0, 0.0), Vector3(-48.0, 8.0, 0.0)],
		[Vector3(42.0, 8.0, 0.0), Vector3(48.0, 8.0, 0.0)],
		[Vector3(0.0, 10.0, 0.0), Vector3(0.0, 18.0, 0.0)],
		[Vector3(-21.5, 8.0, -21.5), Vector3(-21.5, 18.0, -21.5)],
	]:
		_check(not _ray(world, probe[0], probe[1]).is_empty(), "Ballistic boundary/sky containment blocks escape %s -> %s" % [probe[0], probe[1]])

	# 8. Verify Fall Recovery catches a player falling into the North Wallrun Canal!
	var jumper := KazanPlayer.new()
	jumper.slot_id = 1
	jumper.settings = preload("res://player/movement_defaults.tres").duplicate() as MovementSettings
	arena.add_child(jumper)
	jumper.global_position = Vector3(-1.5, -1.2, -32.0)
	jumper.velocity = Vector3(0.0, -6.0, 0.0)
	var recovered := false
	for _step in range(50):
		jumper.velocity.y -= jumper.settings.gravity * (1.0 / 60.0)
		jumper.move_and_slide()
		await physics_frame
		if jumper.global_position.y >= 0.0 and jumper.velocity.is_zero_approx():
			recovered = true
			break
	_check(recovered, "Ballistic FallRecovery catches canal fall and snaps player to safe deck (pos=%s)" % str(jumper.global_position))

	# 9. Verify 4-viewport shared-World3D smoke on Ballistic District.
	await _test_four_shared_viewports(arena, [
		Vector3(-38.0, 3.0, 0.0),
		Vector3(38.0, 3.0, 0.0),
		Vector3(1.5, 4.5, 2.0),
		Vector3(0.0, 4.5, -24.0),
	], "Ballistic District")

	arena.queue_free()
	await _frames(2)


func _test_four_shared_viewports(arena: Node3D, cam_positions: Array[Vector3], label: String) -> void:
	var holder := Control.new()
	holder.name = "FourViewTest"
	root.add_child(holder)
	var world := arena.get_world_3d()
	var viewports: Array[SubViewport] = []
	for i in range(4):
		var vp := SubViewport.new()
		vp.size = Vector2i(320, 180)
		vp.own_world_3d = false
		vp.world_3d = world
		vp.audio_listener_enable_3d = false
		holder.add_child(vp)
		var cam := Camera3D.new()
		cam.far = 120.0
		cam.fov = 75.0
		vp.add_child(cam)
		cam.global_position = cam_positions[i]
		cam.look_at(Vector3.ZERO, Vector3.UP)
		cam.current = true
		viewports.append(vp)
	await _frames(4)
	var all_shared := true
	for vp in viewports:
		if vp.world_3d != world:
			all_shared = false
	_check(all_shared and viewports.size() == 4, "%s runs 4 independent split-screen viewports sharing one World3D" % label)
	holder.queue_free()
	await _frames(2)
