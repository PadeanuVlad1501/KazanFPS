extends SceneTree
## Asynchronous integration smoke (separate from synchronous runner).
## godot --headless --path . --script res://tests/core/core_smoke.gd
var failures: Array[String] = []
var count: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, description: String) -> void:
	count += 1
	if not ok:
		failures.append(description)
		printerr("FAIL: ", description)

func _axis(id: int, axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = id
	event.axis = axis
	event.axis_value = value
	return event

func _button(id: int, button: JoyButton, down: bool) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = id
	event.button_index = button
	event.pressed = down
	return event

func _frames(num: int) -> void:
	for i in range(num):
		await physics_frame
		await process_frame

func _hit(source: int, amount: float) -> DamageEvent:
	var hit := DamageEvent.new()
	hit.source_id = source
	hit.weapon_id = &"test"
	hit.amount = amount
	return hit

func _run() -> void:
	var game := (load("res://ui/local_game.tscn") as PackedScene).instantiate() as KazanLocalGame
	root.add_child(game)
	await process_frame
	game.settings.use_graybox_fixture = true # Keep the existing graybox-specific geometry assertions.
	game.settings.kill_limit = 5
	game.settings.respawn_delay = 1.0
	_check(game.join_device(10) == 1 and game.join_device(11) == 2, "Two simulated devices join lobby")
	if not game.start_match():
		printerr("FAIL: cannot start match")
		quit(1)
		return
	await _frames(8)
	var local := game.match_node
	var p1 := local.players[1]
	var p2 := local.players[2]
	_check(game.views.cameras.size() == 2 and game.views.huds.size() == 2, "Two independent viewport cameras and HUDs")
	_check(local.audio_listener != null and local.audio_listener.is_current() and root.audio_listener_enable_3d, "One active shared 3D listener on main viewport")
	for cam in game.views.cameras.values():
		_check(cam.get_viewport().world_3d == local.get_world_3d(), "Each viewport shares authoritative world")
		_check(not cam.get_viewport().audio_listener_enable_3d, "Split-screen viewport does not duplicate world audio")
	_check(game.views.cameras[1].cull_mask & 32 != 0 and game.views.cameras[1].cull_mask & 64 == 0 and game.views.cameras[1].cull_mask & 2 == 0, "Camera sees own viewmodel, excludes others and own body")
	# Grounded crouch/jump state transitions are exercised using the same router.
	game._input(_button(10, JOY_BUTTON_RIGHT_STICK, true))
	game._input(_button(10, JOY_BUTTON_RIGHT_STICK, false))
	await _frames(3)
	_check(p1.crouched and is_equal_approx(p1.capsule.height, KazanPlayer.CROUCH_HEIGHT), "R3 changes capsule and camera crouch")
	game._input(_button(10, JOY_BUTTON_RIGHT_STICK, true))
	game._input(_button(10, JOY_BUTTON_RIGHT_STICK, false))
	await _frames(3)
	_check(not p1.crouched and is_equal_approx(p1.capsule.height, KazanPlayer.STAND_HEIGHT), "Stand restored on clear floor")
	game._input(_button(10, JOY_BUTTON_A, true))
	game._input(_button(10, JOY_BUTTON_A, false))
	await _frames(8)
	_check(p1.global_position.y > 0.2 and p1.velocity.y > 0, "Jump uses physics movement")
	await _frames(55)
	var before1 := p1.global_position
	var before2 := p2.global_position
	game._input(_axis(10, JOY_AXIS_LEFT_Y, -1.0))
	await _frames(15)
	game._input(_axis(10, JOY_AXIS_LEFT_Y, 0.0))
	_check(p1.global_position.distance_to(before1) > 0.4 and p2.global_position.distance_to(before2) < 0.15, "Simulated controller moves only player 1")
	game._input(_axis(10, JOY_AXIS_LEFT_Y, -1.0))
	game._input(_button(10, JOY_BUTTON_LEFT_STICK, true))
	await _frames(4)
	game._input(_button(10, JOY_BUTTON_RIGHT_STICK, true))
	game._input(_button(10, JOY_BUTTON_RIGHT_STICK, false))
	await _frames(3)
	_check(p1.slide_left > 0.0 and p1.slide_lock > 0.0 and p1.crouched, "Grounded sprint+crouch starts a timed slide")
	game._input(_button(10, JOY_BUTTON_LEFT_STICK, false))
	game._input(_axis(10, JOY_AXIS_LEFT_Y, 0.0))
	game._input(_button(10, JOY_BUTTON_RIGHT_STICK, true))
	game._input(_button(10, JOY_BUTTON_RIGHT_STICK, false))
	await _frames(3)
	# Arrange a clear line of sight in the development graybox, settle physics.
	p1.global_transform = Transform3D(Basis.IDENTITY, Vector3(3, 0.08, 9))
	p2.global_transform = Transform3D(Basis.IDENTITY, Vector3(3, 0.08, 5))
	p1.velocity = Vector3.ZERO
	p2.velocity = Vector3.ZERO
	p1.aim.rotation.x = 0.0
	p1.health.end_protection()
	p2.health.end_protection()
	await _frames(6)
	var ctx := p1.inventory.context
	var ray := ctx.raycast(ctx.get_aim_origin(), ctx.get_aim_direction(), 60)
	_check(int(ray.get("target_id", 0)) == 2, "Real physics ray reaches opponent in clear lane")
	_check(is_equal_approx(local.combat.aim_factor(p1, 0.25), 0.75), "Aim friction near a visible opponent")
	_check(ctx.melee_targets(ctx.get_aim_origin(), ctx.get_aim_direction(), 6.0, 50.0) == [2], "Directional melee query returns unique visible enemy")
	if p1.inventory.get_active() is CorePlaceholderWeapon:
		game._input(_axis(10, JOY_AXIS_TRIGGER_RIGHT, 1.0))
		await _frames(2)
		game._input(_axis(10, JOY_AXIS_TRIGGER_RIGHT, 0.0))
		_check(is_equal_approx(p2.health.base_hp, 75.0), "R2 routed through placeholder, context, ray and authoritative HP")
		_check(p1.inventory.get_active().get_hud_state()["ammo"] == 7 and p1.hit_marker_left > 0, "Ammo independently consumed and actual hit marker shown")
	p2.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.08, -5))
	p1.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.08, 5))
	await _frames(4)
	var blocked := ctx.raycast(ctx.get_aim_origin(), ctx.get_aim_direction(), 60)
	_check(not blocked.is_empty() and int(blocked.get("target_id", 0)) == 0, "Central wall blocks direct hitscan")
	_check(is_equal_approx(local.combat.aim_factor(p1, 0.25), 1.0) and ctx.melee_targets(ctx.get_aim_origin(), ctx.get_aim_direction(), 15.0, 50.0).is_empty(), "Occluded target receives neither aim friction nor melee hit")
	game._pause("test pause")
	_check(paused and game.in_pause and not local.combat.try_apply_damage(2, _hit(1, 5)), "Global pause blocks combat")
	game._resume()
	_check(not paused and not game.in_pause, "Resume")
	game._joy_changed(11, false)
	_check(paused and game.registry.disconnected == [2], "Disconnect pauses and reserves slot")
	game._rebind_first(12)
	game._resume()
	_check(not paused and game.registry.slot_for(12) == 2 and p2.input.device == 12, "Explicit rebind and resume")
	for kill in range(5):
		p2.health.end_protection()
		_check(local.combat.try_apply_damage(2, _hit(1, 150.0)), "Kill %d goes through authoritative damage" % (kill + 1))
		if kill < 4:
			await _frames(70)
			_check(p2.health.alive and p2.health.base_hp == 100 and local.rules.scores[1] == kill + 1, "Timed respawn and score %d" % (kill + 1))
	_check(game.ended and local.rules.winner_id == 1 and not local.combat.try_apply_damage(2, _hit(1, 10.0)), "FFA winner freezes combat")
	game._rematch()
	await _frames(2)
	_check(game.match_node.rules.active and game.match_node.rules.scores[1] == 0, "Rematch clears scores")
	game._return_lobby()
	await process_frame
	game.join_device(13)
	game.join_device(14)
	game.settings.mode = MatchSettings.Mode.TDM
	game._default_teams()
	_check(game.start_match(), "Four simulated devices start 2v2")
	await _frames(6)
	local = game.match_node
	_check(game.views.cameras.size() == 4 and game.views.huds.size() == 4 and local.players.size() == 4, "Four player 2x2 views")
	local.players[3].health.end_protection()
	local.players[2].health.end_protection()
	_check(not local.combat.try_apply_damage(3, _hit(1, 100.0)), "TDM teammate damage rejected")
	_check(local.combat.try_apply_damage(2, _hit(1, 100.0)) and local.rules.team_scores[1] == 1, "TDM enemy kill increments team score")
	for kill in range(1, 5):
		await _frames(70)
		local.players[2].health.end_protection()
		_check(local.combat.try_apply_damage(2, _hit(1, 100.0)), "TDM scoring kill %d" % (kill + 1))
	_check(game.ended and local.rules.winner_id == 1 and local.rules.team_scores[1] == 5, "Team winner at adjustable goal")
	game._return_lobby()
	await process_frame
	game._leave(4)
	game.settings.mode = MatchSettings.Mode.FFA
	_check(game.start_match(), "Three-player FFA starts")
	await _frames(3)
	_check(game.views.cameras.size() == 3, "Three-player layout renders only three cameras")
	game._return_lobby()
	game.queue_free()
	await process_frame
	print("CORE SMOKE: checks=", count, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
