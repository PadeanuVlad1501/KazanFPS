extends SceneTree
## Cross-PR integration: actual lobby/matches on all three production maps.
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", description)

func _frames(num: int) -> void:
	for i in num:
		await physics_frame
		await process_frame

func _shared_audio(game: KazanLocalGame) -> bool:
	var local := game.match_node
	if not is_instance_valid(local.audio_listener) or not local.audio_listener.is_current() or not root.audio_listener_enable_3d:
		return false
	for camera in game.views.cameras.values():
		if camera.get_viewport().audio_listener_enable_3d or camera.get_world_3d() != local.get_world_3d():
			return false
	return true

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
	for device in [10, 11, 12, 13]:
		game.join_device(device)
	_check(game.settings.map_id == MapRegistry.FOUNDRY and not game.settings.allow_placeholders, "Lobby defaults to Foundry and real arsenal")
	_check(game.start_match(), "Start production Foundry from lobby")
	if not is_instance_valid(game.match_node):
		quit(1)
		return
	await _frames(6)
	_check(game.match_node.arena is FoundryArena and game.views.cameras.size() == 4, "Foundry remains a direct MatchArena with four views")
	_check(_shared_audio(game), "Foundry has one current listener on shared world")
	game._return_lobby()
	await process_frame
	for mode in [MatchSettings.Mode.FFA, MatchSettings.Mode.TDM]:
		game._set_mode(mode)
		game.settings.map_id = MapRegistry.FREIGHT_DISTRICT
		_check(game.start_match(), "Start Freight District in mode %d" % mode)
		if not is_instance_valid(game.match_node):
			quit(1)
			return
		await _frames(6)
		var local := game.match_node
		var host := local.arena as SceneArenaHost
		_check(host != null and host.production and host.map_root is FreightDistrictArena and host.spawn_points.size() == 16, "Freight registers real geometry and 16 spawns")
		var grounded := local.players.size() == 4
		for p in local.players.values():
			grounded = grounded and p.is_on_floor() and p.abilities == null and p.inventory.get_active() is ArsenalWeapon
		_check(grounded and local.combat.npcs == null and game.views.ballistic_huds.is_empty(), "Four grounded real players, no Ballistic state")
		_check(_shared_audio(game), "Freight keeps shared audio routing")
		game._return_lobby()
		await process_frame
	game._set_mode(MatchSettings.Mode.BALLISTIC)
	_check(game.settings.map_id == MapRegistry.BALLISTIC_DISTRICT, "Ballistic defaults to the real district")
	_check(game.start_match(), "Start production Ballistic from lobby")
	var m := game.match_node as BallisticMatch
	if m == null:
		quit(1)
		return
	await _frames(8)
	_check(m.host.production and m.host.map_root is BallisticDistrictArena and game.views.ballistic_huds.size() == 4, "Actual Ballistic District and four HUDs")
	_check(m.host.neutral_spawns.size() >= 4 and m.host.neutral_zones.size() == 1 and m.director.alive_count() == 4, "Four sentries in actual neutral zone")
	var players_ready := true
	for p in m.players.values():
		players_ready = players_ready and p.is_on_floor() and ZoneUtil.contains_any(m.host.buy_zones[p.team_id], p.global_position) and p.abilities != null
	_check(players_ready, "Four players grounded inside their respective authored buy zones")
	_check(_shared_audio(game), "Ballistic preserves single listener and shared world")
	_check(m.try_purchase(1, &"dash") == BallisticShop.OK and m.economy.get_credits(1) == 600, "Purchases work inside real buy zone")
	_check(not m.combat.try_apply_damage(2, _hit(1, 25.0)), "Buy phase still blocks combat")
	m.round_rules.phase_remaining = 0.02
	await _frames(8)
	_check(m.director.active and m.combat.accepting_damage, "Combat starts and enables neutral AI")
	var weapon := m.players[1].inventory.get_active() as ArsenalWeapon
	var ammo := int(weapon.get_hud_state()["ammo"])
	var fire := InputEventJoypadMotion.new()
	fire.device = 10
	fire.axis = JOY_AXIS_TRIGGER_RIGHT
	fire.axis_value = 1.0
	game._input(fire)
	await _frames(2)
	fire.axis_value = 0.0
	game._input(fire)
	_check(int(weapon.get_hud_state()["ammo"]) == ammo - 1 and weapon.sound.stream != null, "Real shot consumes ammo and assigns an audio stream in live match")
	var npc_id: int = m.director.bots.keys()[0]
	var credits := m.economy.get_credits(1)
	_check(m.combat.try_apply_damage(npc_id, _hit(1, 500.0)) and m.economy.get_credits(1) == credits + m.ballistic.neutral_kill_reward, "Real district NPC kill correctly credits shooter")
	_check(m.combat.try_apply_damage(2, _hit(1, 500.0)) and m.combat.try_apply_damage(4, _hit(1, 500.0)), "Team elimination accepted during combat")
	await _frames(4)
	_check(m.round_rules.team_wins[1] == 1 and m.round_rules.phase == BallisticRoundRules.Phase.ROUND_END, "Round win resolves in actual district")
	m.round_rules.phase_remaining = 0.02
	await _frames(6)
	_check(m.round_rules.round_number == 2 and m.director.alive_count() == 4 and m.players[2].health.alive, "Round reset restores players and sentries")
	game._return_lobby()
	game.queue_free()
	await process_frame
	print("PRODUCTION MAPS SMOKE: checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
