extends RefCounted
## Synchronous Ballistic logic suite: economy ledger, bounty, round state
## machine, timeout resolution, shop validation, ability state, self-revive
## health, ability input routing, team validation and map registration.
var checks: int = 0
var failures: Array[String] = []


func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures.append(detail)


func hit(amount: float, source: int = 2) -> DamageEvent:
	var event := DamageEvent.new()
	event.source_id = source
	event.weapon_id = &"test"
	event.amount = amount
	return event


func button(device: int, index: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = index
	event.pressed = true
	return event


func run(tree: SceneTree) -> Dictionary:
	checks = 0
	failures.clear()
	var defaults := load("res://core/ballistic/ballistic_defaults.tres") as BallisticSettings
	var catalog := AbilityCatalog.load_default()
	check(defaults != null and catalog != null, "Ballistic defaults and ability catalog load from resources")
	check(defaults.rounds_to_win == 5 and defaults.buy_time == 25.0 and defaults.combat_time == 150.0 and defaults.round_end_time == 5.0, "Round defaults: first to 5, 25s buy, 150s combat, 5s end")
	check(defaults.start_credits == 1000 and defaults.round_stipend == 500 and defaults.win_bonus == 150 and defaults.player_kill_reward == 250 and defaults.neutral_kill_reward == 100 and defaults.bounty_bonus == 300, "Economy defaults match the brief")
	check(defaults.weapon_prices.get(defaults.starter_weapon_slot, -1) == 0 and defaults.bounty_reveal_interval == 0.0 and defaults.npc_count >= 4, "Free starter, reveal off by default, at least four NPCs")
	var expected := {&"double_jump": 350, &"dash": 400, &"wallrun": 500, &"extra_health": 450, &"self_revive": 1800, &"kill_reload": 300, &"lifesteal": 350, &"phase_shift": 700, &"decoy": 450}
	var prices_ok := catalog.abilities.size() == expected.size()
	for id in expected:
		var def := catalog.get_ability(id)
		prices_ok = prices_ok and def != null and def.price == expected[id]
	check(prices_ok, "All nine abilities are in the data catalog with initial prices")
	check(catalog.get_ability(&"dash").active and catalog.get_ability(&"phase_shift").active and catalog.get_ability(&"decoy").active and not catalog.get_ability(&"double_jump").active, "Dash/phase/decoy are active, the rest passive")
	check(is_equal_approx(catalog.get_ability(&"dash").cooldown, 6.0) and is_equal_approx(catalog.get_ability(&"phase_shift").cooldown, 25.0) and is_equal_approx(catalog.get_ability(&"decoy").cooldown, 20.0), "Active cooldowns 6/25/20 s")

	# --- Economy ledger -----------------------------------------------------
	var economy := BallisticEconomy.new()
	var ids: Array[int] = [1, 2, 3, 4]
	economy.start(ids, 1000)
	check(economy.get_credits(3) == 1000, "Starting credits per player")
	check(economy.award(1, 250, "kill:1:3") and not economy.award(1, 250, "kill:1:3") and economy.get_credits(1) == 1250, "Keyed award pays exactly once")
	check(not economy.award(2, 250, "kill:1:3") and economy.get_credits(2) == 1000, "Same event key cannot pay a different player")
	check(not economy.try_spend(2, 1001) and economy.get_credits(2) == 1000, "Insufficient funds rejected without change")
	check(economy.try_spend(2, 1000) and economy.get_credits(2) == 0, "Exact spend allowed")
	check(not economy.award(9, 100, "x") and not economy.award(1, 0, "zero") and not economy.award(1, 50, ""), "Unknown player, zero amount and empty key rejected")
	economy.start(ids, 1000)
	check(economy.get_credits(1) == 1000 and not economy.was_paid("kill:1:3"), "New match resets credits and ledger")

	# --- Bounty -------------------------------------------------------------
	var bounty := BallisticBounty.new()
	var teams: Dictionary[int, int] = {1: 1, 2: 2, 3: 1, 4: 2}
	bounty.assign(1, teams)
	check(bounty.get_target(1) == 2 and bounty.get_target(3) == 4 and bounty.get_target(2) == 1 and bounty.get_target(4) == 3, "Round 1 deterministic opposing targets")
	check(bounty.get_target(1) != bounty.get_target(3) and bounty.get_target(2) != bounty.get_target(4), "Both enemies covered by each 2v2 team")
	bounty.assign(2, teams)
	check(bounty.get_target(1) == 4 and bounty.get_target(3) == 2, "Assignment rotates next round, still balanced")
	check(not bounty.claim(1, 2) and bounty.claim(1, 4) and not bounty.claim(1, 4), "Only own target claims, exactly once")
	check(not bounty.claim(3, NeutralBot.ID_BASE + 1), "Neutral IDs never satisfy a bounty")
	var duel: Dictionary[int, int] = {1: 1, 2: 2}
	bounty.assign(1, duel)
	check(bounty.get_target(1) == 2 and bounty.get_target(2) == 1, "1v1 targets each other")

	# --- Round state machine -------------------------------------------------
	var config := defaults.duplicate() as BallisticSettings
	var rules := BallisticRoundRules.new()
	rules.start(config)
	check(rules.begin_round() and rules.phase == BallisticRoundRules.Phase.BUY and rules.round_number == 1 and is_equal_approx(rules.phase_remaining, 25.0), "Round 1 opens 25s buy phase")
	check(not rules.begin_round(), "Cannot begin a round while one is running")
	check(rules.tick(24.9) == BallisticRoundRules.Phase.IDLE and rules.phase == BallisticRoundRules.Phase.BUY, "Buy timer runs in simulation time")
	check(rules.tick(0.2) == BallisticRoundRules.Phase.BUY and rules.phase == BallisticRoundRules.Phase.COMBAT and is_equal_approx(rules.phase_remaining, 150.0), "Buy expiry starts 150s combat")
	rules.start(config)
	rules.begin_round()
	rules.tick(25.0)
	check(rules.tick(150.0) == BallisticRoundRules.Phase.COMBAT and rules.phase == BallisticRoundRules.Phase.COMBAT, "Combat expiry is reported for timeout resolution")
	check(rules.finish_round(0, "time") and rules.draws == 1 and rules.team_wins[1] == 0 and rules.team_wins[2] == 0, "Draw awards no round win")
	check(not rules.finish_round(1, "again") and rules.team_wins[1] == 0, "Round cannot finish twice")
	check(rules.tick(5.0) == BallisticRoundRules.Phase.ROUND_END and not rules.match_over, "Round end lasts 5s")
	for i in 5:
		rules.begin_round()
		rules.tick(25.0)
		rules.finish_round(1, "elim")
		rules.tick(5.0)
	check(rules.match_over and rules.match_winner == 1 and rules.team_wins[1] == 5 and rules.phase == BallisticRoundRules.Phase.MATCH_END, "First to 5 wins the match")
	check(not rules.begin_round(), "No rounds after match end")
	config.max_rounds = 3
	rules.start(config)
	for winner in [1, 0, 2]:
		rules.begin_round()
		rules.tick(25.0)
		rules.finish_round(winner, "cap")
		rules.tick(5.0)
	check(rules.match_over and rules.match_winner == 0 and rules.rounds_played == 3, "Round cap with tied wins ends in a match draw")
	check(BallisticRoundRules.resolve_timeout({1: {"standing": 2, "health": 0.2}, 2: {"standing": 1, "health": 1.0}}) == 1, "Timeout: more survivors wins")
	check(BallisticRoundRules.resolve_timeout({1: {"standing": 1, "health": 0.4}, 2: {"standing": 1, "health": 0.9}}) == 2, "Timeout: equal survivors -> health fraction")
	check(BallisticRoundRules.resolve_timeout({1: {"standing": 0, "health": 0.0}, 2: {"standing": 0, "health": 0.0}}) == 0, "Timeout: full tie is a draw")

	# --- Ability state, shop validation ---------------------------------------
	var shop := BallisticShop.new()
	shop.build(defaults, catalog)
	check(shop.find(&"weapon_last_stand").is_empty() and not shop.find(&"weapon_chimera").is_empty() and not shop.find(&"dash").is_empty(), "Shop lists paid weapons and abilities, not the free starter")
	var state := PlayerAbilities.new(catalog, null)
	var buyer := {"phase_ok": true, "in_zone": true, "alive": true, "credits": 1000, "owned_weapons": [2], "abilities": state}
	check(shop.validate(&"dash", buyer) == BallisticShop.OK, "Valid purchase passes")
	buyer["phase_ok"] = false
	check(shop.validate(&"dash", buyer) == BallisticShop.ERR_PHASE, "Out-of-phase purchase rejected")
	buyer["phase_ok"] = true
	buyer["in_zone"] = false
	check(shop.validate(&"dash", buyer) == BallisticShop.ERR_ZONE, "Outside buy zone rejected")
	buyer["in_zone"] = true
	check(shop.validate(&"self_revive", buyer) == BallisticShop.ERR_FUNDS, "Insufficient credits rejected")
	check(shop.validate(&"weapon_last_stand", buyer) == BallisticShop.ERR_UNKNOWN and shop.validate(&"nope", buyer) == BallisticShop.ERR_UNKNOWN, "Unknown items rejected")
	buyer["owned_weapons"] = [2, 4]
	check(shop.validate(&"weapon_chimera", buyer) == BallisticShop.ERR_OWNED, "Duplicate weapon rejected")
	check(state.grant(&"dash") and not state.grant(&"dash") and shop.validate(&"dash", buyer) == BallisticShop.ERR_OWNED, "Duplicate ability rejected")
	check(state.grant(&"decoy") and state.can_grant(&"phase_shift") == BallisticShop.ERR_SLOTS, "Third active ability rejected: two slots")
	check(state.grant(&"double_jump") and state.grant(&"lifesteal"), "Passives do not consume active slots")
	check(state.active_slots == [&"dash", &"decoy"], "Actives fill slots in purchase order")
	state.swap_slots()
	check(state.active_slots == [&"decoy", &"dash"], "Ability slots are configurable (swap)")
	check(not state.try_activate(1), "Abilities cannot activate outside combat")
	state.combat_enabled = true
	check(state.try_activate(1) and state.is_dashing() and is_equal_approx(state.cooldown_left(&"dash"), 6.0), "Dash activates and starts a 6s cooldown")
	check(not state.try_activate(1), "Cooldown blocks reactivation")
	state.tick(5.9)
	check(not state.try_activate(1), "Still cooling at 5.9s")
	state.tick(0.1)
	check(state.try_activate(1), "Ready again after exactly 6s of simulation time")
	state.reset_round()
	check(state.owned.is_empty() and state.active_slots == [&"", &""] and state.cooldowns.is_empty() and not state.is_dashing(), "Round reset clears purchases, slots and cooldowns")
	state.grant(&"phase_shift")
	state.combat_enabled = true
	check(state.try_activate(0) and state.is_phased(), "Phase shift starts")
	var shot := InputFrame.new()
	shot.primary_pressed = true
	shot.primary_held = true
	shot.reload_pressed = true
	shot.select_slot = 3
	var filtered := state.filter_weapon_frame(shot)
	check(not filtered.primary_pressed and not filtered.primary_held and not filtered.reload_pressed and filtered.select_slot == 0, "Phased players cannot shoot, reload or swap")
	state.tick(2.0)
	check(not state.is_phased() and state.filter_weapon_frame(shot).primary_pressed, "Phase ends after 2s")
	state.reset_round()

	# --- Health: self revive, lifesteal, extra health, kill reload -------------
	var host := Node3D.new()
	tree.root.add_child(host)
	var hp := HealthComponent.new()
	hp.player_id = 1
	host.add_child(hp)
	var none := WeaponModifiers.new()
	hp.reset_for_spawn(none, 0.0)
	var deaths: Array[int] = []
	var downs: Array[int] = []
	var revives: Array[int] = []
	hp.died.connect(func(_v: int, source: int, _w: StringName): deaths.append(source))
	hp.went_down.connect(func(_v: int, source: int, _w: StringName): downs.append(source))
	hp.revived.connect(func(v: int): revives.append(v))
	hp.revive_available = true
	hp.revive_channel = 5.0
	hp.revive_hp = 30.0
	var poison := hit(150.0, 3)
	poison.poison_duration = 3.0
	poison.poison_dps = 2.0
	check(hp.receive(poison) and hp.alive and hp.downed and downs == [3] and deaths.is_empty() and hp.poison_remaining == 0.0, "Lethal hit with self-revive downs instead of killing")
	hp.tick(4.9)
	check(hp.downed and hp.base_hp == 0.0, "No regen/poison while channeling")
	hp.tick(0.1)
	check(not hp.downed and hp.alive and hp.base_hp == 30.0 and revives == [1], "Revive completes after 5s at 30 HP")
	check(hp.receive(hit(40.0, 4)) and not hp.alive and deaths == [4], "Revive is once per round; next lethal hit kills")
	hp.reset_for_spawn(none, 0.0)
	check(not hp.revive_available and not hp.downed, "Respawn clears revive state")
	hp.revive_available = true
	hp.receive(hit(100.0, 2))
	check(hp.downed and hp.receive(hit(1.0, 4)) and not hp.alive and deaths == [4, 4], "Damage during channel interrupts; finisher is credited once")
	hp.reset_for_spawn(none, 0.0)
	hp.revive_available = true
	hp.environmental_death()
	check(not hp.alive and not hp.downed and deaths == [4, 4, 0], "Falling out bypasses self-revive")
	hp.reset_for_spawn(none, 0.0)
	hp.receive(hit(50.0))
	check(is_equal_approx(hp.heal(10.0), 10.0) and hp.base_hp == 60.0 and is_equal_approx(hp.heal(100.0), 40.0) and hp.base_hp == 100.0, "Heal is clamped to max")
	host.free()

	# --- Ability input routing (DS4 and keyboard) ------------------------------
	var pad_a := PlayerInputAdapter.new(20)
	var pad_b := PlayerInputAdapter.new(21)
	pad_a.feed(button(20, JOY_BUTTON_LEFT_SHOULDER))
	pad_b.feed(button(20, JOY_BUTTON_RIGHT_SHOULDER))
	pad_a.feed(button(20, JOY_BUTTON_Y))
	pad_a.feed(button(20, JOY_BUTTON_DPAD_DOWN))
	var a_extra := pad_a.sample_extras()
	check(a_extra.ability_1_pressed and a_extra.shop_buy and a_extra.shop_down and not a_extra.ability_2_pressed, "L1/Triangle/D-pad map to ability and shop edges")
	check(not pad_b.sample_extras().any(), "Another device's buttons never reach this slot")
	check(not pad_a.sample_extras().any(), "Ability edges do not repeat")
	pad_a.feed(button(20, JOY_BUTTON_RIGHT_SHOULDER))
	pad_a.flush()
	check(not pad_a.sample_extras().any(), "Flush clears pending ability edges")
	var kb := PlayerInputAdapter.new(DeviceRegistry.KEYBOARD)
	for code in [KEY_Q, KEY_E, KEY_F, KEY_G, KEY_UP]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = true
		kb.feed(key)
	var k_extra := kb.sample_extras()
	check(k_extra.ability_1_pressed and k_extra.ability_2_pressed and k_extra.shop_buy and k_extra.shop_swap and k_extra.shop_up, "Keyboard Q/E/F/G/arrows map to ability and shop edges")

	# --- Team validation and map registry --------------------------------------
	var match_rules := MatchRules.new()
	var ballistic_config := MatchSettings.new()
	ballistic_config.mode = MatchSettings.Mode.BALLISTIC
	var three: Array[int] = [1, 2, 3]
	var paired: Dictionary[int, int] = {1: 1, 2: 1, 3: 2, 4: 2}
	check(not match_rules.start(three, teams, ballistic_config) and match_rules.start(ids, teams, ballistic_config), "Ballistic requires balanced teams")
	var uneven: Dictionary[int, int] = {1: 1, 2: 1, 3: 1, 4: 2}
	check(not match_rules.start(ids, uneven, ballistic_config) and match_rules.start(ids, paired, ballistic_config), "Uneven 3v1 Ballistic rejected, other 2v2 pairing accepted")
	check(ballistic_config.is_team_mode() and not MatchSettings.new().is_team_mode(), "FFA stays the only non-team mode")
	var standard_default := MapRegistry.FOUNDRY if MapRegistry.is_available(MapRegistry.get_entry(MapRegistry.FOUNDRY)) else MapRegistry.GRAYBOX
	check(MapRegistry.default_map(MatchSettings.Mode.FFA) == standard_default and MapRegistry.default_map(MatchSettings.Mode.TDM) == standard_default, "FFA/TDM prefer production Foundry with graybox fallback")
	var district_ready := ResourceLoader.exists("res://maps/ballistic_district.tscn", "PackedScene")
	check(MapRegistry.default_map(MatchSettings.Mode.BALLISTIC) == (MapRegistry.BALLISTIC_DISTRICT if district_ready else MapRegistry.BALLISTIC_FIXTURE), "Ballistic default prefers Ballistic District, else the labeled fixture")
	check(MapRegistry.is_available(MapRegistry.get_entry(MapRegistry.FREIGHT_DISTRICT)) == ResourceLoader.exists("res://maps/freight_district.tscn", "PackedScene"), "Freight District availability is detected, not preloaded")
	check(MapRegistry.supports(MapRegistry.FREIGHT_DISTRICT, MatchSettings.Mode.FFA) and MapRegistry.supports(MapRegistry.FREIGHT_DISTRICT, MatchSettings.Mode.TDM) and not MapRegistry.supports(MapRegistry.FREIGHT_DISTRICT, MatchSettings.Mode.BALLISTIC), "Freight District registered for FFA/TDM")
	check(MapRegistry.supports(MapRegistry.BALLISTIC_DISTRICT, MatchSettings.Mode.BALLISTIC) and not MapRegistry.supports(MapRegistry.BALLISTIC_DISTRICT, MatchSettings.Mode.FFA), "Ballistic District registered for Ballistic only")
	check(MapRegistry.resolve(MapRegistry.BALLISTIC_FIXTURE, MatchSettings.Mode.FFA) == standard_default, "Incompatible map selection falls back to the mode default")
	if not district_ready:
		check(MapRegistry.resolve(MapRegistry.BALLISTIC_DISTRICT, MatchSettings.Mode.BALLISTIC) == MapRegistry.BALLISTIC_FIXTURE, "Unavailable production map falls back to the fixture")

	# --- Zone math ------------------------------------------------------------
	var zone_host := Node3D.new()
	tree.root.add_child(zone_host)
	var area := Area3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 2, 6)
	shape.shape = box
	area.add_child(shape)
	zone_host.add_child(area)
	area.global_position = Vector3(10, 1, 0)
	check(ZoneUtil.contains(area, Vector3(11.9, 0, 2.9)) and not ZoneUtil.contains(area, Vector3(12.2, 0, 0)) and ZoneUtil.contains(area, Vector3(12.2, 0, 0), 0.5), "Zone footprint containment with margin")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var inside := true
	for i in 20:
		inside = inside and ZoneUtil.contains(area, ZoneUtil.random_point(area, rng))
	check(inside, "Patrol points are sampled inside the zone")
	zone_host.free()
	return {"checks": checks, "failures": failures.duplicate()}
