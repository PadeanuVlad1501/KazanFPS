extends SceneTree
## Asynchronous Ballistic integration smoke (separate from the synchronous runner).
## godot --headless --path . --script res://tests/core/ballistic_smoke.gd
## Drives the production lobby/match/viewports with four simulated controllers on
## the labeled Ballistic test fixture (production Ballistic District not merged).
var failures: Array[String] = []
var count: int = 0
var game: KazanLocalGame
var m: BallisticMatch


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


func _press(id: int, button: JoyButton) -> void:
	game._input(_button(id, button, true))
	game._input(_button(id, button, false))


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


func _skip_phase() -> void:
	m.round_rules.phase_remaining = 0.02
	await _frames(3)


func _credits() -> Array[int]:
	return [m.economy.get_credits(1), m.economy.get_credits(2), m.economy.get_credits(3), m.economy.get_credits(4)]


func _place(player: KazanPlayer, at: Vector3, yaw: float) -> void:
	player.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	player.velocity = Vector3.ZERO


func _run() -> void:
	game = (load("res://ui/local_game.tscn") as PackedScene).instantiate() as KazanLocalGame
	root.add_child(game)
	await process_frame
	for device in [10, 11, 12, 13]:
		game.join_device(device)
	game._set_mode(MatchSettings.Mode.BALLISTIC)
	var listed: Array = []
	for i in game.map_choice.item_count:
		listed.append(game.map_choice.get_item_metadata(i))
	_check(listed.has("ballistic_fixture") and listed.has("ballistic_district") and not listed.has("graybox"), "Lobby lists Ballistic maps only in Ballistic mode")
	game.settings.map_id = MapRegistry.BALLISTIC_FIXTURE
	_check(game.teams == {1: 1, 2: 2, 3: 1, 4: 2} and game._valid_match(), "Four controllers form balanced 2v2 teams")
	if not game.start_match():
		printerr("FAIL: cannot start Ballistic match")
		quit(1)
		return
	await _frames(6)
	m = game.match_node as BallisticMatch
	_check(m != null and m.host != null and m.host.map_id == MapRegistry.BALLISTIC_FIXTURE and not m.host.production, "Ballistic match runs on the labeled test fixture")
	_check(game.views.cameras.size() == 4 and game.views.ballistic_huds.size() == 4, "Four viewports with Ballistic HUD overlays")
	_check(m.audio_listener != null and m.audio_listener.is_current(), "Shared audio listener preserved")
	_check(m.players[1].inventory.get_active() is ArsenalWeapon and m.players[1].inventory.active_slot == 2, "Real arsenal loads; everyone starts with the free Last Stand")
	_check(m.round_rules.phase == BallisticRoundRules.Phase.BUY and m.round_rules.round_number == 1 and not m.combat.accepting_damage, "Round 1 buy phase, damage closed")
	_check(_credits() == [1000, 1000, 1000, 1000], "Starting credits 1000 each")
	_check(m.director.bots.size() == 4 and m.director.alive_count() == 4 and not m.director.active, "Four neutral sentries spawned, idle during buy")
	var all_have := true
	for id in m.players:
		all_have = all_have and m.players[id].abilities != null and m.host.buy_zones[m.players[id].team_id].size() == 1 and ZoneUtil.contains_any(m.host.buy_zones[m.players[id].team_id], m.players[id].global_position)
	_check(all_have, "Every player has ability state and starts in its team buy zone")
	_check(not m.combat.try_apply_damage(2, _hit(1, 50.0)) and m.players[2].health.base_hp == 100.0, "No enemy damage during buy phase")
	var ammo_before: int = m.players[1].inventory.get_active().get_hud_state()["ammo"]
	game._input(_axis(10, JOY_AXIS_TRIGGER_RIGHT, 1.0))
	await _frames(3)
	game._input(_axis(10, JOY_AXIS_TRIGGER_RIGHT, 0.0))
	_check(m.players[1].inventory.get_active().get_hud_state()["ammo"] == ammo_before, "No weapon fire during buy phase")

	# --- Purchases through per-slot controller input -------------------------
	# One navigation edge per physics tick per device (edges are not counted).
	for i in 4:
		_press(10, JOY_BUTTON_DPAD_DOWN)
		await _frames(1)
	_press(11, JOY_BUTTON_DPAD_UP)
	await _frames(2)
	_check(m.shop_index[1] == 4 and m.shop_index[2] == m.shop.items.size() - 1, "Shop cursor is per player/device")
	_check(m.shop.items[4]["id"] == &"dash", "Fifth shop entry is Dash")
	_press(10, JOY_BUTTON_Y)
	await _frames(2)
	_check(m.economy.get_credits(1) == 600 and m.abilities[1].owns(&"dash") and m.abilities[1].active_slots[0] == &"dash", "Triangle buys Dash into slot 1")
	_press(10, JOY_BUTTON_Y)
	await _frames(2)
	_check(m.economy.get_credits(1) == 600 and m.shop_message[1] == "Already owned", "Duplicate purchase rejected atomically")
	for i in 3:
		_press(10, JOY_BUTTON_DPAD_DOWN)
		await _frames(1)
	_press(10, JOY_BUTTON_Y)
	await _frames(2)
	_check(m.economy.get_credits(1) == 600 and not m.abilities[1].owns(&"self_revive") and m.shop_message[1] == "Not enough credits", "Unaffordable self-revive rejected without charge")
	_check(m.try_purchase(1, &"double_jump") == BallisticShop.OK and m.economy.get_credits(1) == 250, "P1 buys double jump")
	_check(m.try_purchase(2, &"phase_shift") == BallisticShop.OK and m.try_purchase(2, &"lifesteal") == BallisticShop.ERR_FUNDS and m.economy.get_credits(2) == 300, "P2 phase shift; lifesteal rejected for funds")
	_check(m.try_purchase(3, &"wallrun") == BallisticShop.OK and m.try_purchase(3, &"extra_health") == BallisticShop.OK and m.economy.get_credits(3) == 50, "P3 wallrun + extra health")
	_check(m.players[3].health.max_base_hp == 125.0 and m.players[3].health.base_hp == 125.0, "Extra health raises max HP to 125 once")
	_check(m.try_purchase(4, &"decoy") == BallisticShop.OK and m.try_purchase(4, &"kill_reload") == BallisticShop.OK and m.economy.get_credits(4) == 250, "P4 decoy + kill reload")
	_check(m.try_purchase(4, &"weapon_chimera") == BallisticShop.ERR_FUNDS and m.players[4].inventory.active_slot == 2, "Unaffordable weapon leaves loadout unchanged")
	# Buy-zone leash: walking forward cannot leave the base during buy phase.
	game._input(_axis(10, JOY_AXIS_LEFT_Y, -1.0))
	await _frames(90)
	game._input(_axis(10, JOY_AXIS_LEFT_Y, 0.0))
	_check(m.players[1].global_position.x < -17.0 and m.players[1].global_position.x > -22.0, "Buy-phase leash keeps the player inside the buy zone")
	game._pause("buy pause")
	game._resume()
	_check(not paused and not m.combat.accepting_damage and m.round_rules.phase == BallisticRoundRules.Phase.BUY, "Resuming during buy phase keeps damage closed")
	_check(game.views.ballistic_huds[1].econ_label.text.begins_with("$250") and game.views.ballistic_huds[1].shop_label.visible, "HUD shows credits and the buy menu")

	# --- Combat ----------------------------------------------------------------
	await _skip_phase()
	_check(m.round_rules.phase == BallisticRoundRules.Phase.COMBAT and m.combat.accepting_damage and m.director.active, "Buy expiry opens combat and activates NPCs")
	_check(m.try_purchase(2, &"lifesteal") == BallisticShop.ERR_PHASE, "Purchases rejected outside buy phase")
	var p1 := m.players[1]
	var p2 := m.players[2]
	var p3 := m.players[3]
	var p4 := m.players[4]
	_place(p1, Vector3(-22, 0.08, 6), -PI / 2.0)
	await _frames(4)
	var dash_start := p1.global_position
	_press(10, JOY_BUTTON_LEFT_SHOULDER)
	await _frames(2)
	_check(m.abilities[1].is_dashing() or Vector2(p1.velocity.x, p1.velocity.z).length() > 15.0, "L1 triggers dash")
	await _frames(12)
	_check(p1.global_position.x - dash_start.x > 3.0 and m.abilities[1].cooldown_left(&"dash") > 5.0, "Dash bursts forward and starts its 6s cooldown")
	_press(10, JOY_BUTTON_LEFT_SHOULDER)
	await _frames(2)
	_check(not m.abilities[1].is_dashing(), "Dash cannot be reused during cooldown")
	var cooldown := m.abilities[1].cooldown_left(&"dash")
	var clock := m.round_rules.phase_remaining
	game._pause("test pause")
	await _frames(30)
	_check(paused and is_equal_approx(m.abilities[1].cooldown_left(&"dash"), cooldown) and is_equal_approx(m.round_rules.phase_remaining, clock), "Pause freezes ability cooldowns and round timer")
	game._resume()
	_check(not paused and m.combat.accepting_damage, "Resume restores the combat damage window")
	await _frames(40)
	_press(10, JOY_BUTTON_A)
	await _frames(14)
	var falling_vy := p1.velocity.y
	_press(10, JOY_BUTTON_A)
	await _frames(2)
	_check(not p1.is_on_floor() and falling_vy < 4.0 and p1.velocity.y > 5.5, "Double jump gives one extra airborne jump")
	await _frames(4)
	var before_third := p1.velocity.y
	_press(10, JOY_BUTTON_A)
	await _frames(2)
	_check(p1.velocity.y < before_third, "Only one extra jump per airtime")
	await _frames(90)
	_check(p1.is_on_floor() and m.abilities[1].air_jumps_left == 1, "Air jump resets on landing")

	# Wallrun on the runnable flank divider (north face, normal -Z).
	_place(p3, Vector3(-6, 1.6, -9.72), -PI / 2.0)
	p3.velocity = Vector3(7.0, 0.0, 2.0)
	game._input(_axis(12, JOY_AXIS_LEFT_Y, -1.0))
	var start_y := p3.global_position.y
	var attached := false
	var peak := start_y
	for i in 12:
		await _frames(1)
		attached = attached or m.abilities[3].is_wallrunning()
		peak = maxf(peak, p3.global_position.y)
	_check(attached, "Wallrun attaches to a ballistic_wallrun_surface wall")
	await _frames(20)
	_check(m.abilities[3].is_wallrunning() and p3.global_position.y > start_y - 0.8 and peak < start_y + 0.3, "Wallrun holds height without climbing")
	_press(12, JOY_BUTTON_A)
	await _frames(2)
	_check(not m.abilities[3].is_wallrunning() and p3.velocity.y > 5.0 and p3.velocity.z < -3.0, "Jump during wallrun wall-jumps away from the wall")
	game._input(_axis(12, JOY_AXIS_LEFT_Y, 0.0))
	await _frames(70)
	_check(m.abilities[3].wallrun_chain == 0 and p3.is_on_floor(), "Wallrun chain resets on landing")
	_place(p3, Vector3(-22, 0.08, -3), -PI / 2.0)

	# Phase shift: invulnerable, cannot shoot, clears after 2s.
	_press(11, JOY_BUTTON_LEFT_SHOULDER)
	await _frames(2)
	_check(m.abilities[2].is_phased() and not m.combat.try_apply_damage(2, _hit(1, 30.0)) and p2.health.base_hp == 100.0, "Phase shift blocks player damage")
	var npc_bolt := _hit(NeutralBot.ID_BASE + 1, 12.0)
	_check(not m.combat.try_apply_npc_damage(2, npc_bolt), "Phase shift blocks neutral damage")
	await _frames(125)
	_check(not m.abilities[2].is_phased() and m.abilities[2].cooldown_left(&"phase_shift") > 20.0, "Phase ends after 2s with a 25s cooldown")

	# Decoy: visual copy, no collision, runs until obstacle/expiry.
	_press(13, JOY_BUTTON_LEFT_SHOULDER)
	await _frames(2)
	var decoys := m.projectiles.find_children("*", "BallisticDecoy", false, false)
	_check(decoys.size() == 1, "L1 spawns exactly one decoy in the shared world")
	if decoys.size() == 1:
		var decoy := decoys[0] as BallisticDecoy
		var decoy_start := decoy.global_position
		_check(decoy.find_children("*", "CollisionObject3D", true, false).is_empty(), "Decoy has no collision body (no blocking, not a target)")
		await _frames(30)
		_check(is_instance_valid(decoy) and decoy.global_position.distance_to(decoy_start) > 2.0, "Decoy runs straight ahead")
		var gone := false
		for i in 300:
			await _frames(1)
			if not is_instance_valid(decoy):
				gone = true
				break
		_check(gone, "Decoy despawns at obstacle/expiry (<= 5s)")

	# Neutral sentry engages a player inside its zone with a telegraphed shot.
	var snapshot := _credits()
	_place(p1, Vector3(-6, 0.08, -6), 0.0)
	var telegraphed := false
	var damaged := false
	for i in 300:
		await _frames(1)
		for bot in m.director.bots.values():
			telegraphed = telegraphed or bot.telegraph_left > 0.0
		if p1.health.base_hp < 100.0:
			damaged = true
			break
	_check(telegraphed and damaged, "Neutral sentry telegraphs then damages a player in the courtyard")
	_check(_credits() == snapshot, "Neutral damage to players awards no credits")
	var think_total := 0
	for bot in m.director.bots.values():
		think_total += bot.thinks
	_check(think_total > 0, "Neutral AI thinks in the shared world")
	_place(p1, Vector3(-22, 0.08, 6), -PI / 2.0)
	await _frames(60)
	var think_after := 0
	var engaged := 0
	for bot in m.director.bots.values():
		think_after += bot.thinks
		if bot.target != null:
			engaged += 1
	_check(think_after - think_total > 0 and think_after - think_total <= m.ballistic.npc_think_budget * 60, "AI think calls are bounded per physics tick")
	_check(engaged == 0, "Sentries drop targets that leave the neutral zone")
	var nav_map := m.get_world_3d().navigation_map
	var detour := NavigationServer3D.map_get_path(nav_map, Vector3(0, 0.1, -6.6), Vector3(0, 0.1, -3.4), true)
	_check(NavigationServer3D.map_get_iteration_id(nav_map) > 0 and detour.size() >= 3, "Baked navigation routes sentries around courtyard cover")
	var probe_bot := m.director.get_bot(NeutralBot.ID_BASE + 2)
	var above := probe_bot.global_position + Vector3(0.0, 3.2, 0.01)
	var down_ray := m.combat.ray_from(p1, above, Vector3.DOWN, 6.0)
	_check(int(down_ray.get("target_id", 0)) == NeutralBot.ID_BASE + 2, "Weapon rays resolve a stable non-player neutral target ID")
	_check(m.combat.melee_query(p1, above, Vector3.DOWN, 6.0, 40.0).has(NeutralBot.ID_BASE + 2), "Melee queries include visible neutrals")
	var first_bot := NeutralBot.ID_BASE + 1
	_check(m.combat.try_apply_damage(first_bot, _hit(1, 100.0)) and not m.director.is_alive(first_bot), "Player damage kills a neutral through the central service")
	await _frames(2)
	_check(m.economy.get_credits(1) == 350 and not m.combat.try_apply_damage(first_bot, _hit(1, 100.0)), "Neutral kill pays +100 exactly once")
	_check(m.director.alive_count() == 3 and m.director.bots.size() == 4, "No neutral respawn within the round")

	# Bounty, kill reload, elimination.
	_check(m.bounty.get_target(4) == 3 and m.bounty.get_target(2) == 1, "Round 1 bounty targets")
	var poison := _hit(4, 10.0)
	poison.poison_duration = 3.0
	poison.poison_dps = 4.0
	m.combat.try_apply_damage(3, poison)
	_check(m.combat.try_apply_damage(3, _hit(4, 500.0)) and not p3.health.alive, "P4 eliminates P3")
	await _frames(30)
	_check(m.economy.get_credits(4) == 250 + 250 + 300, "Kill + bounty paid once despite pending poison")
	_check(m.round_rules.phase == BallisticRoundRules.Phase.COMBAT, "Round continues while a teammate survives")
	_check(game.views.cameras[3].global_position.distance_to(p1.aim.global_position) < 4.0, "Eliminated player spectates a living teammate")
	var weapon := p4.inventory.get_active() as ArsenalWeapon
	game._input(_axis(13, JOY_AXIS_TRIGGER_RIGHT, 1.0))
	await _frames(2)
	game._input(_axis(13, JOY_AXIS_TRIGGER_RIGHT, 0.0))
	await _frames(2)
	_press(13, JOY_BUTTON_X)
	await _frames(2)
	_check(weapon.ammo < weapon.tuning.capacity and m.abilities[4].reload_boosts == 1 and weapon.reload_remaining <= weapon.tuning.reload_time * 0.7 + 0.001, "Kill reload makes the next reload 30% faster")
	_check(m.abilities[4].kill_reload_window == 0.0, "Kill reload is consumed, never stacked")
	_check(m.combat.try_apply_damage(1, _hit(2, 500.0)) and not p1.health.alive, "P2 eliminates P1")
	await _frames(3)
	_check(m.round_rules.phase == BallisticRoundRules.Phase.ROUND_END and m.round_rules.last_round_winner == 2 and m.round_rules.team_wins[2] == 1, "Team elimination wins the round (NPCs never count)")
	_check(_credits() == [350, 1000, 50, 950], "Round 1 ledger: kills, bounties, neutral and win bonus")
	_check(not m.combat.try_apply_damage(2, _hit(4, 10.0)) and not m.combat.accepting_damage, "Round end closes damage")

	# --- Round 2: reset, stipend, weapons, lifesteal, self-revive, simultaneous kills
	await _skip_phase()
	_check(m.round_rules.phase == BallisticRoundRules.Phase.BUY and m.round_rules.round_number == 2, "Round 2 buy phase")
	_check(_credits() == [850, 1500, 550, 1450], "Round stipend +500, credits persist")
	_check(m.abilities[1].owned.is_empty() and m.abilities[1].active_slots == [&"", &""] and p3.health.max_base_hp == 100.0, "Purchases and extra health reset each round")
	_check(p1.health.alive and p3.health.alive and p1.health.base_hp == 100.0 and m.director.alive_count() == 4, "All players and sentries restored")
	_check(m.bounty.get_target(1) == 4 and m.bounty.get_target(3) == 2, "Bounties rotate deterministically")
	m.economy.award(1, 2000, "test:grant:2", "test grant")
	_check(m.try_purchase(1, &"self_revive") == BallisticShop.OK and m.try_purchase(1, &"lifesteal") == BallisticShop.OK and m.economy.get_credits(1) == 700, "P1 self revive + lifesteal")
	_check(m.try_purchase(3, &"weapon_moonblade") == BallisticShop.OK and p3.inventory.active_slot == 3 and p3.inventory.allowed_slots == [2, 3], "Weapon purchase equips it for the round")
	_check(m.try_purchase(4, &"weapon_reaper") == BallisticShop.OK and p4.health.bonus_hp == 50.0 and p4.mods.walk_speed_override == 14.0, "Reaper purchase applies its existing modifiers (no rebalance)")
	_check(m.try_purchase(2, &"weapon_chimera") == BallisticShop.OK and _credits() == [700, 700, 0, 800], "Purchases debit atomically")
	await _skip_phase()
	_press(12, JOY_BUTTON_DPAD_UP)
	await _frames(2)
	_check(p3.inventory.active_slot == 3, "Combat swap to an unowned weapon is rejected")
	_press(12, JOY_BUTTON_DPAD_RIGHT)
	await _frames(2)
	_check(p3.inventory.active_slot == 2 and p3.inventory.switch_remaining > 59.0, "Owned weapons swap under the existing 60s lock")
	m.combat.try_apply_damage(1, _hit(2, 50.0))
	_check(m.combat.try_apply_damage(4, _hit(1, 500.0)) and not p4.health.alive, "P1 eliminates bounty target P4")
	await _frames(2)
	_check(p1.health.base_hp == 60.0 and m.economy.get_credits(1) == 700 + 250 + 300, "Lifesteal heals 10 HP on a credited kill")
	_check(m.combat.try_apply_damage(1, _hit(2, 500.0)) and p1.health.alive and p1.health.downed, "Self revive: lethal damage downs P1")
	_check(m.economy.get_credits(2) == 700, "Downing awards no kill credit")
	var downed_at := p1.global_position
	game._input(_axis(10, JOY_AXIS_LEFT_Y, -1.0))
	_press(10, JOY_BUTTON_LEFT_SHOULDER)
	await _frames(30)
	game._input(_axis(10, JOY_AXIS_LEFT_Y, 0.0))
	_check(Vector2(p1.global_position.x - downed_at.x, p1.global_position.z - downed_at.z).length() < 0.05 and m.round_rules.phase == BallisticRoundRules.Phase.COMBAT, "Downed player is immobile; round waits for the revive")
	_check(m.hud_snapshot(1)["downed"] and game.views.ballistic_huds[1].banner.text.begins_with("DOWNED"), "HUD shows the downed channel")
	await _frames(285)
	_check(not p1.health.downed and p1.health.alive and is_equal_approx(p1.health.base_hp, 30.0), "Revive completes after 5s at 30 HP")
	_check(m.combat.try_apply_damage(3, _hit(2, 500.0)), "P2 eliminates bounty target P3")
	await _frames(2)
	_check(m.economy.get_credits(2) == 700 + 250 + 300, "P2 kill + bounty")
	m.combat.try_apply_damage(1, _hit(2, 500.0))
	m.combat.try_apply_damage(2, _hit(1, 500.0))
	_check(not p1.health.alive and not p2.health.alive, "Simultaneous trade (delayed hit from a dead source still lands)")
	await _frames(3)
	_check(m.round_rules.phase == BallisticRoundRules.Phase.ROUND_END and m.round_rules.last_round_winner == 0 and m.round_rules.draws == 1 and m.round_rules.team_wins[1] == 0 and m.round_rules.team_wins[2] == 1, "Simultaneous wipe is a draw with no round win")
	_check(_credits() == [1500, 1500, 0, 800], "Trade kills pay once each; draws pay no win bonus")

	# --- Round 3: timeout resolution ----------------------------------------
	await _skip_phase()
	await _skip_phase()
	_check(m.round_rules.phase == BallisticRoundRules.Phase.COMBAT and m.round_rules.round_number == 3, "Round 3 combat")
	_check(m.combat.try_apply_damage(4, _hit(3, 500.0)), "P3 eliminates P4")
	await _frames(2)
	m.round_rules.phase_remaining = 0.02
	await _frames(3)
	_check(m.round_rules.last_round_winner == 1 and m.round_rules.last_round_reason == "time expired" and m.round_rules.team_wins[1] == 1, "Timeout goes to the team with more survivors")
	_check(m.economy.get_credits(1) == 1500 + 500 + 150 and m.economy.get_credits(3) == 0 + 500 + 250 + 300 + 150, "Timeout win bonus and bounty")

	# --- Round 4: neutral kill of a player, pending revive on team wipe --------
	await _skip_phase()
	_check(m.try_purchase(1, &"self_revive") == BallisticShop.OK, "P1 buys self revive again in round 4")
	await _skip_phase()
	snapshot = _credits()
	_check(not m.combat.try_apply_npc_damage(3, _hit(NeutralBot.ID_BASE + 99, 500.0)), "Unknown neutral source rejected")
	_check(m.combat.try_apply_npc_damage(3, _hit(NeutralBot.ID_BASE + 2, 500.0)) and not p3.health.alive, "A neutral sentry can eliminate a player")
	await _frames(2)
	_check(_credits() == snapshot, "Neutral kills of players award no credits")
	m.combat.try_apply_damage(1, _hit(2, 500.0))
	_check(p1.health.downed, "Last team-1 player is downed with revive pending")
	await _frames(30)
	_check(m.round_rules.phase == BallisticRoundRules.Phase.COMBAT, "Pending revive keeps the team in the round")
	_check(m.combat.try_apply_damage(1, _hit(4, 5.0)) and not p1.health.alive, "Damage interrupts the revive")
	await _frames(3)
	_check(m.round_rules.last_round_winner == 2 and m.round_rules.team_wins[2] == 2, "Team wipe resolves after the interrupted revive")
	_check(m.economy.get_credits(4) == snapshot[3] + 250 + 300 + 150 and m.economy.get_credits(2) == snapshot[1] + 150, "Finisher credited once (kill + bounty); downer gets win bonus only")

	# --- Match end and rematch -------------------------------------------------
	await _skip_phase()
	await _skip_phase()
	m.round_rules.team_wins[2] = 4
	m.combat.try_apply_damage(1, _hit(2, 500.0))
	m.combat.try_apply_damage(3, _hit(2, 500.0))
	await _frames(3)
	_check(m.round_rules.match_over and m.round_rules.match_winner == 2, "Fifth round win ends the match")
	await _skip_phase()
	_check(game.ended and m.rules.winner_id == 2 and not m.rules.active and game.overlay_label.text.begins_with("Team 2 wins Ballistic 5"), "Match result overlay shows the Ballistic winner")
	_check(not m.combat.try_apply_damage(2, _hit(1, 10.0)), "No damage after match end")
	game._rematch()
	await _frames(3)
	m = game.match_node as BallisticMatch
	_check(m != null and _credits() == [1000, 1000, 1000, 1000] and m.round_rules.round_number == 1 and m.round_rules.team_wins[2] == 0, "Rematch resets credits, rounds and score")

	# --- No ability leakage into FFA/TDM ------------------------------------------
	for mode in [MatchSettings.Mode.FFA, MatchSettings.Mode.TDM]:
		game._return_lobby()
		await process_frame
		game._set_mode(mode)
		_check(game.start_match(), "Mode %d starts after Ballistic" % mode)
		await _frames(4)
		var local := game.match_node
		var leak := local is BallisticMatch or local.combat.npcs != null or not (local.arena is GrayboxArena)
		for id in local.players:
			leak = leak or local.players[id].abilities != null
		_press(10, JOY_BUTTON_LEFT_SHOULDER)
		await _frames(3)
		_check(not leak and game.views.ballistic_huds.is_empty(), "Mode %d has no abilities, NPCs or Ballistic HUD" % mode)
		_check(local.players[1].inventory.allowed_slots.is_empty() and local.players[1].health.max_base_hp == 100.0, "Mode %d keeps all weapon slots and 100 HP" % mode)
	game._return_lobby()
	game.queue_free()
	await process_frame
	print("BALLISTIC SMOKE: checks=", count, " failures=", failures.size())
	quit(0 if failures.is_empty() else 1)
