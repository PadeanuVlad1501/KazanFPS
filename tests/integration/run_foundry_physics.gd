extends SceneTree
## Actual physics/world + production match regression. The root suite is synchronous.
## godot --headless --path . --script res://tests/integration/run_foundry_physics.gd

var checks := 0
var failures: Array[String] = []
var samples := 0
var route_samples: Dictionary[String, PackedVector3Array] = {}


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


func _ray(world: World3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return world.direct_space_state.intersect_ray(query)


func _has_floor(world: World3D, foot: Vector3) -> bool:
	var hit := _ray(world, foot + Vector3.UP * .42, foot - Vector3.UP * .36)
	if hit.is_empty():
		return false
	var position: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	return absf(position.y - foot.y) <= .075 and normal.y >= cos(deg_to_rad(30.0))


func _capsule_clear(world: World3D, foot: Vector3, rise: float = .12, mask: int = 1, exclude: Array[RID] = []) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = KazanPlayer.RADIUS
	shape.height = KazanPlayer.STAND_HEIGHT - .02
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * (KazanPlayer.STAND_HEIGHT * .5 + rise))
	query.collision_mask = mask
	query.exclude = exclude
	return world.direct_space_state.intersect_shape(query, 1).is_empty()


func _check_route(world: World3D, name: String, points: PackedVector3Array) -> void:
	var ok := true
	var traversable := PackedVector3Array()
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var steps := maxi(1, ceili(a.distance_to(b) / .40))
		for step in range(steps + 1):
			var p := a.lerp(b, float(step) / float(steps))
			samples += 1
			if not _has_floor(world, p) or not _capsule_clear(world, p):
				printerr("Route obstruction or unsupported floor ", name, " at ", p)
				ok = false
				break
			traversable.append(p)
		if not ok:
			break
	if ok:
		route_samples[name] = traversable
	_check(ok, "Continuous walkable capsule clearance: " + name)


func _connected(world: World3D, a: PackedVector3Array, b: PackedVector3Array) -> bool:
	# Two physically clear route samples must actually meet at the same
	# elevation; crossing map projection alone is not a connection.
	for p in a:
		for q in b:
			if p.distance_squared_to(q) <= .45 * .45 and absf(p.y - q.y) < .16:
				var midpoint := (p + q) * .5
				if _has_floor(world, midpoint) and _capsule_clear(world, midpoint):
					return true
	return false


func _check_network(world: World3D, expected: int) -> void:
	var reachable: Array[String] = ["north_loop"]
	var frontier: Array[String] = ["north_loop"]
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
	_check(reachable.size() == expected, "All %d sampled spawn exits and routes form one connected walkable network; missing %s" % [expected, missing])


func _geometry() -> void:
	var arena := (load("res://maps/foundry/foundry.tscn") as PackedScene).instantiate() as FoundryArena
	root.add_child(arena)
	await _frames(3)
	var world := arena.get_world_3d()
	for i in range(arena.markers.size()):
		var foot := arena.spawn_points[i].origin
		_check(_has_floor(world, foot - Vector3.UP * .08) and _capsule_clear(world, foot, 0), "Spawn %d has supporting floor and standing clearance" % i)
		_check(_ray(world, foot + Vector3.UP * 1.6, foot + Vector3.UP * 1.6 - arena.spawn_points[i].basis.z * 1.5).is_empty(), "Spawn %d faces a clear exit" % i)
		_check_route(world, "spawn_%d" % i, arena.spawn_routes[i])
	for name: String in arena.routes:
		_check_route(world, name, arena.routes[name])
	_check_network(world, arena.routes.size() + arena.spawn_routes.size())
	for at in [Vector3(0, 1.6, 21), Vector3(0, 1.6, -21), Vector3(28, 1.6, 0), Vector3(-28, 1.6, 0)]:
		var end: Vector3 = at + Vector3(at.x, 0, at.z).normalized() * 5
		_check(not _ray(world, at, end).is_empty(), "Visible perimeter wall blocks ray at " + str(at))
	_check(not _ray(world, Vector3(0, 1.6, 5), Vector3(0, 1.6, -5)).is_empty(), "Furnace blocks central LOS")
	_check(_ray(world, Vector3(26, 1.6, 18), Vector3(26, 1.6, -18)).is_empty(), "Long rim sniper lane remains clear")
	_check(_ray(world, Vector3(0, 1.6, 4.4), Vector3(0, 1.6, 19.0)).is_empty(), "Open mid lane connects to rim")
	arena.free()
	await _frames(2)


func _make_match(count: int, mode: MatchSettings.Mode, loadout: int = 2) -> LocalMatch:
	var registry := DeviceRegistry.new()
	var teams: Dictionary[int, int] = {}
	var loadouts: Dictionary[int, int] = {}
	for i in range(1, count + 1):
		registry.join(30 + i)
		teams[i] = 1 if i % 2 == 1 else 2
		loadouts[i] = loadout
	var settings := MatchSettings.new()
	settings.mode = mode
	settings.respawn_delay = 1.0
	settings.spawn_protection = 1.0
	var local := LocalMatch.new()
	root.add_child(local)
	if not local.initialize(registry, teams, loadouts, settings):
		_check(false, "LocalMatch.initialize %d players mode %d" % [count, mode])
		local.free()
		return null
	return local


func _check_match(count: int, mode: MatchSettings.Mode) -> void:
	var local := _make_match(count, mode)
	if local == null:
		return
	await _frames(5)
	var label := "%d players %s" % [count, "FFA" if mode == MatchSettings.Mode.FFA else "TDM"]
	_check(local.arena is FoundryArena and local.players.size() == count and local.combat.players.size() == count, "Production Foundry match: " + label)
	var world := local.get_world_3d()
	for id: int in local.players:
		var player := local.players[id]
		var foot := player.global_position
		var excludes: Array[RID] = [player.get_rid()]
		_check(player.health.alive and player.is_on_floor() and _has_floor(world, foot) and _capsule_clear(world, foot, .025, 3, excludes), "Clear grounded initial player %d: %s" % [id, label])
		for other: int in local.players:
			if other < id:
				_check(foot.distance_to(local.players[other].global_position) > 1.6, "Distinct occupied initial markers: " + label)
		var all_real := true
		for slot in range(1, 5):
			all_real = all_real and local.players[id].inventory.weapons[slot] is ArsenalWeapon
		_check(all_real, "All four real weapons registered for player %d: %s" % [id, label])
	var p1 := local.players[1]
	var p2 := local.players[2]
	_check(not local._spawn_clear(p1, p2.global_position + Vector3.UP * .08), "Occupied spawn rejected: " + label)
	_check(not local._spawn_clear(p1, Vector3(26, 1.0, 0)), "Unsupported spawn rejected: " + label)
	_check(not local._spawn_clear(p1, Vector3(23, .08, 8.6)), "Blocked spawn rejected: " + label)
	var victim := p2
	victim.health.end_protection()
	var hit := DamageEvent.new()
	hit.source_id = 1
	hit.weapon_id = &"foundry_test"
	hit.amount = 150
	_check(local.combat.try_apply_damage(2, hit) and not victim.health.alive, "Actual match death: " + label)
	await _frames(66)
	_check(victim.health.alive and victim.is_on_floor(), "Timed safe respawn: " + label)
	var near_other := false
	for id: int in local.players:
		if id != 2:
			near_other = near_other or victim.global_position.distance_to(local.players[id].global_position) < 1.6
	_check(not near_other and _capsule_clear(world, victim.global_position, .025, 3, [victim.get_rid()]), "Respawn capsule clear of geometry and other players: " + label)
	var points := (local.arena as FoundryArena).spawn_points
	var pos := victim.global_position
	var nearest := INF
	for marker in points:
		nearest = minf(nearest, pos.distance_to(marker.origin))
	_check(nearest < .20, "Respawn uses authored marker: " + label)
	local.free()
	await _frames(2)


func _axis(player: KazanPlayer, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = player.input.device
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = value
	player.input.feed(event)


func _pose(player: KazanPlayer, start: Vector3, target: Vector3) -> void:
	var horizontal := Vector3(target.x - start.x, 0, target.z - start.z).normalized()
	player.global_transform = Transform3D(Basis.looking_at(horizontal, Vector3.UP), start + Vector3.UP * .08)
	player.velocity = Vector3.ZERO
	player.aim.rotation.x = 0
	player.input.flush()


func _drive(local: LocalMatch, lanes: Array[Dictionary], label: String) -> void:
	var finished: Array[bool] = []
	for lane: Dictionary in lanes:
		_pose(local.players[lane["id"]], lane["start"], lane["end"])
		finished.append(false)
	await _frames(5)
	for lane: Dictionary in lanes:
		_axis(local.players[lane["id"]], -1)
	# Drive actual KazanPlayer.move_and_slide via per-device snapshots, no test
	# teleport along the route. Stop each independently at the measured endpoint.
	for tick in range(280):
		await _frames(1)
		for index in range(lanes.size()):
			if finished[index]:
				continue
			var lane: Dictionary = lanes[index]
			var player := local.players[lane["id"]]
			var start: Vector3 = lane["start"]
			var target: Vector3 = lane["end"]
			var planar := Vector3(target.x - start.x, 0, target.z - start.z).normalized()
			if (player.global_position - target).dot(planar) >= -0.12:
				finished[index] = true
				_axis(player, 0)
		if not finished.has(false):
			break
	for lane: Dictionary in lanes:
		_axis(local.players[lane["id"]], 0)
	await _frames(15)
	for index in range(lanes.size()):
		var lane: Dictionary = lanes[index]
		var player := local.players[lane["id"]]
		var target: Vector3 = lane["end"]
		_check(finished[index] and player.health.alive and player.is_on_floor() and absf(player.global_position.y - target.y) < .24 and player.global_position.distance_to(target) < 1.2,
			"%s player %d traverses ramp: actual %s expected %s" % [label, lane["id"], player.global_position, target])


func _movement_routes() -> void:
	var local := _make_match(4, MatchSettings.Mode.FFA)
	if local == null:
		return
	await _frames(4)
	var lanes: Array[Dictionary] = [
		{"id": 1, "start": Vector3(-17, 0, -15.0), "end": Vector3(-17, 3.0, -2.5)},
		{"id": 2, "start": Vector3(-17, 0, 15.0), "end": Vector3(-17, 3.0, 2.5)},
		{"id": 3, "start": Vector3(17, 0, -15.0), "end": Vector3(17, 3.0, -2.5)},
		{"id": 4, "start": Vector3(17, 0, 15.0), "end": Vector3(17, 3.0, 2.5)},
	]
	await _drive(local, lanes, "All four ground ramps ascending concurrently")
	for lane: Dictionary in lanes:
		var start: Vector3 = lane["start"]
		lane["start"] = lane["end"]
		lane["end"] = start
	await _drive(local, lanes, "All four ground ramps descending concurrently")
	var connectors: Array[Dictionary] = [
		{"id": 1, "start": Vector3(-16.5, 3, 0), "end": Vector3(-5.3, 4.8, 0)},
		{"id": 3, "start": Vector3(16.5, 3, 0), "end": Vector3(5.3, 4.8, 0)},
	]
	await _drive(local, connectors, "Both gantry connectors ascending")
	for lane: Dictionary in connectors:
		var start: Vector3 = lane["start"]
		lane["start"] = lane["end"]
		lane["end"] = start
	await _drive(local, connectors, "Both gantry connectors descending")
	# The center's staggered consoles must leave a traversable passage.
	await _drive(local, [{"id": 1, "start": Vector3(-5.3, 4.8, 0), "end": Vector3(5.3, 4.8, 0)}], "Gantry crossing")
	# The perimeter must bound real player movement, not just rays.
	var p := local.players[1]
	_pose(p, Vector3(28, 0, 0), Vector3(35, 0, 0))
	await _frames(4)
	_axis(p, -1.0)
	await _frames(55)
	_axis(p, 0)
	_check(p.global_position.x < 29.5 and p.global_position.x > 28.5 and p.is_on_floor(), "Player collides with visible perimeter and cannot escape")
	local.free()
	await _frames(2)


func _combat_lanes() -> void:
	var local := _make_match(2, MatchSettings.Mode.FFA, 4)
	if local == null:
		return
	var p1 := local.players[1]
	var p2 := local.players[2]
	_pose(p1, Vector3(0, 0, 5.2), Vector3(0, 0, -5.2))
	_pose(p2, Vector3(0, 0, -5.2), Vector3(0, 0, 5.2))
	await _frames(4)
	p1.health.end_protection()
	p2.health.end_protection()
	var ctx := p1.inventory.context
	var hit := ctx.raycast(ctx.get_aim_origin(), ctx.get_aim_direction(), 100)
	_check(not hit.is_empty() and int(hit.get("target_id", -1)) == 0, "Production combat ray blocked by furnace")
	_check(ctx.melee_targets(ctx.get_aim_origin(), ctx.get_aim_direction(), 15.0, 50.0).is_empty(), "Production melee LOS blocked by furnace")
	var shot := InputFrame.new()
	shot.primary_pressed = true
	shot.secondary_pressed = true
	shot.secondary_held = true
	p1.inventory.get_active().step_input(shot, 0.0)
	_check(p2.health.base_hp == 100.0 and p1.inventory.get_active().get_hud_state()["ammo"] == 30, "Real Chimera shot consumes ammo but cannot penetrate furnace")
	_pose(p1, Vector3(26, 0, 8), Vector3(26, 0, -8))
	_pose(p2, Vector3(26, 0, -8), Vector3(26, 0, 8))
	await _frames(4)
	p1.inventory.get_active().step_input(shot, 1.0)
	_check(p2.health.base_hp == 50.0, "Real Chimera flat damage across open Foundry rim lane")
	local.free()
	await _frames(2)


func _lobby_views() -> void:
	var game := (load("res://ui/local_game.tscn") as PackedScene).instantiate() as KazanLocalGame
	root.add_child(game)
	await process_frame
	for i in range(2):
		game.join_device(50 + i)
	_check(game.start_match(), "Production lobby starts two-player Foundry without map override")
	await _frames(4)
	_check(game.match_node.arena is FoundryArena and game.views.cameras.size() == 2, "Two production cameras render Foundry")
	for camera: Camera3D in game.views.cameras.values():
		_check(camera.get_world_3d() == game.match_node.get_world_3d() and camera.cull_mask & 1 != 0, "Two-player view shares map world and layer")
	game._return_lobby()
	await process_frame
	for i in range(2, 4):
		game.join_device(50 + i)
	game.settings.mode = MatchSettings.Mode.TDM
	game._default_teams()
	_check(game.start_match(), "Production lobby starts four-player Foundry TDM")
	await _frames(4)
	_check(game.match_node.arena is FoundryArena and game.views.cameras.size() == 4, "Four production cameras render Foundry")
	for camera: Camera3D in game.views.cameras.values():
		_check(camera.get_world_3d() == game.match_node.get_world_3d() and camera.cull_mask & 1 != 0, "Four-player view shares map world and layer")
	game._return_lobby()
	game.queue_free()
	await process_frame


func _run() -> void:
	await _geometry()
	for count in [2, 3, 4]:
		await _check_match(count, MatchSettings.Mode.FFA)
	for count in [2, 4]:
		await _check_match(count, MatchSettings.Mode.TDM)
	await _movement_routes()
	await _combat_lanes()
	await _lobby_views()
	print("FOUNDRY PHYSICS: checks=", checks, " failures=", failures.size(), " route samples=", samples)
	quit(0 if failures.is_empty() else 1)
