class_name BallisticMatch
extends LocalMatch
## Round-based 2v2 (or 1v1) Ballistic mode with a bounty economy and neutral
## NPCs, layered on the existing shared-world match. FFA/TDM never instantiate
## this class, so their behavior and players (abilities == null) are unchanged.
##
## Authority: BallisticRoundRules (phases/timers), BallisticEconomy (credits,
## keyed idempotent ledger), BallisticBounty (targets), LocalCombatService (all
## damage). HUD reads hud_snapshot(); it never drives the simulation.

signal round_started(round_number: int)
signal combat_started(round_number: int)
signal round_ended(round_number: int, winner_team: int, reason: String)
signal purchase_attempted(player_id: int, item_id: StringName, result: StringName)

const FEED_SECONDS: float = 5.0

## Optional overrides; defaults load from res://core/ballistic/*.tres.
var ballistic: BallisticSettings = null
var catalog: AbilityCatalog = null
var round_rules := BallisticRoundRules.new()
var economy := BallisticEconomy.new()
var bounty := BallisticBounty.new()
var shop := BallisticShop.new()
var abilities: Dictionary[int, PlayerAbilities] = {}
var director: NeutralDirector
var host: SceneArenaHost
var owned_weapons: Dictionary[int, Array] = {}
var shop_index: Dictionary[int, int] = {}
var shop_message: Dictionary[int, String] = {}
var round_spawns: Dictionary[int, Transform3D] = {}
var kill_feed: Array[Dictionary] = []
var sim_time: float = 0.0
var _elimination_dirty: bool = false


static func load_default_settings() -> BallisticSettings:
	return load("res://core/ballistic/ballistic_defaults.tres") as BallisticSettings


func initialize(registry: DeviceRegistry, teams: Dictionary[int, int], _loadouts: Dictionary[int, int], settings: MatchSettings) -> bool:
	if ballistic == null:
		ballistic = load_default_settings().duplicate(true) as BallisticSettings
	if catalog == null:
		catalog = AbilityCatalog.load_default()
	var config := settings.duplicate() as MatchSettings
	config.mode = MatchSettings.Mode.BALLISTIC
	config.spawn_protection = 0.0
	config.time_limit = 0.0
	config.regeneration_delay = ballistic.regeneration_delay
	config.regeneration_rate = ballistic.regeneration_rate if ballistic.regeneration_enabled else 0.0
	var starter: Dictionary[int, int] = {}
	for id in registry.slot_ids():
		starter[id] = ballistic.starter_weapon_slot
	if not super.initialize(registry, teams, starter, config):
		return false
	host = arena as SceneArenaHost
	if host == null or not host.has_ballistic_layout():
		push_error("Ballistic needs a map exposing ballistic_team_1_spawn and ballistic_team_2_spawn markers")
		rules.active = false
		combat.accepting_damage = false
		return false
	shop.build(ballistic, catalog)
	economy.start(registry.slot_ids(), ballistic.start_credits)
	for id in players:
		var player := players[id]
		var state := PlayerAbilities.new(catalog, player)
		state.shop_handler = _on_shop_input
		if ballistic.leash_to_buy_zone:
			state.leash_check = func(position: Vector3) -> bool: return _in_buy_area(id, position)
		player.abilities = state
		abilities[id] = state
		shop_index[id] = 0
		shop_message[id] = ""
	director = NeutralDirector.new()
	director.name = "NeutralNPCs"
	director.settings = ballistic
	director.combat = combat
	director.spawns = host.neutral_spawns
	director.zones = host.neutral_zones
	director.effects_parent = projectiles
	add_child(director)
	director.npc_died.connect(_on_npc_died)
	combat.npcs = director
	round_rules.start(ballistic)
	_begin_round()
	return true


func damage_window_open() -> bool:
	return rules.active and round_rules.phase == BallisticRoundRules.Phase.COMBAT


func phase() -> BallisticRoundRules.Phase:
	return round_rules.phase


# --- Round lifecycle ----------------------------------------------------

func _sorted_ids() -> Array[int]:
	var ids: Array[int] = []
	for id in players:
		ids.append(id)
	ids.sort()
	return ids


func _begin_round() -> void:
	if not round_rules.begin_round():
		return
	var round_index := round_rules.round_number
	_clear_world()
	if round_index > 1:
		for id in _sorted_ids():
			economy.award(id, ballistic.round_stipend, "stipend:%d:%d" % [round_index, id], "Round stipend")
	var team_index := {1: 0, 2: 0}
	for id in _sorted_ids():
		var player := players[id]
		var state := abilities[id]
		state.reset_round()
		state.buy_phase = true
		state.combat_enabled = false
		owned_weapons[id] = [ballistic.starter_weapon_slot]
		player.inventory.allowed_slots.assign(owned_weapons[id])
		player.inventory.force_equip(ballistic.starter_weapon_slot)
		player.inventory.switch_remaining = 0.0
		var spawns: Array = host.team_spawns[player.team_id]
		var spawn: Transform3D = spawns[team_index[player.team_id] % spawns.size()]
		team_index[player.team_id] += 1
		round_spawns[id] = spawn
		player.respawn(spawn, 0.0)
		player.sim_enabled = true
		shop_message[id] = ""
	bounty.assign(round_index, rules.teams)
	director.active = false
	director.spawn_round()
	combat.accepting_damage = false
	_elimination_dirty = false
	_feed("Round %d — buy phase" % round_index)
	round_started.emit(round_index)


func _start_combat() -> void:
	combat.accepting_damage = true
	for id in _sorted_ids():
		abilities[id].buy_phase = false
		abilities[id].combat_enabled = true
		players[id].flush_actions()
	director.active = true
	_feed("Fight!")
	combat_started.emit(round_rules.round_number)


func _end_round(winner_team: int, reason: String) -> void:
	var round_index := round_rules.round_number
	if not round_rules.finish_round(winner_team, reason):
		return
	combat.accepting_damage = false
	director.active = false
	for id in _sorted_ids():
		var player := players[id]
		abilities[id].combat_enabled = false
		abilities[id].cancel_transient()
		player.health.poison_remaining = 0.0
		player.flush_actions()
	if winner_team in [1, 2]:
		for id in _sorted_ids():
			if players[id].team_id == winner_team:
				economy.award(id, ballistic.win_bonus, "win:%d:%d" % [round_index, id], "Round win")
	for child in projectiles.get_children():
		child.queue_free()
	_feed(("Team %d wins round %d" % [winner_team, round_index] if winner_team > 0 else "Round %d drawn" % round_index) + " — " + reason)
	round_ended.emit(round_index, winner_team, reason)


func _finish_match() -> void:
	rules.winner_id = round_rules.match_winner
	rules.active = false
	director.active = false
	_finish()


func _clear_world() -> void:
	for child in projectiles.get_children():
		projectiles.remove_child(child)
		child.queue_free()


func _physics_process(delta: float) -> void:
	if not rules.active:
		return
	sim_time += delta
	_age_feed(delta)
	if round_rules.phase == BallisticRoundRules.Phase.COMBAT and _elimination_dirty:
		_elimination_dirty = false
		_check_elimination()
	match round_rules.tick(delta):
		BallisticRoundRules.Phase.BUY:
			_start_combat()
		BallisticRoundRules.Phase.COMBAT:
			_resolve_timeout()
		BallisticRoundRules.Phase.ROUND_END:
			if round_rules.match_over:
				_finish_match()
			else:
				_begin_round()


## standing = alive and not downed; pending = downed with a revive channel running.
func team_status(team: int) -> Dictionary:
	var standing := 0
	var pending := 0
	var health := 0.0
	for player: KazanPlayer in players.values():
		if player.team_id != team or not player.health.alive:
			continue
		if player.health.downed:
			pending += 1
			continue
		standing += 1
		var hp := player.health
		health += (hp.base_hp + hp.bonus_hp) / maxf(1.0, hp.max_base_hp + hp.bonus_capacity)
	return {"standing": standing, "pending": pending, "health": health}


func _check_elimination() -> void:
	var one := team_status(1)
	var two := team_status(2)
	# A pending self-revive keeps its team in the round (bounded by the channel).
	var out_one: bool = one["standing"] == 0 and one["pending"] == 0
	var out_two: bool = two["standing"] == 0 and two["pending"] == 0
	if out_one and out_two:
		_end_round(0, "both teams eliminated")
	elif out_one:
		_end_round(2, "team 1 eliminated")
	elif out_two:
		_end_round(1, "team 2 eliminated")


func _resolve_timeout() -> void:
	# Downed players do not count as surviving at the buzzer.
	var winner := BallisticRoundRules.resolve_timeout({1: team_status(1), 2: team_status(2)})
	_end_round(winner, "time expired")


# --- Kills and rewards -----------------------------------------------------

func _on_death(victim_id: int, source_id: int, _weapon_id: StringName) -> void:
	if not rules.active or not players.has(victim_id):
		return
	_elimination_dirty = true
	var round_index := round_rules.round_number
	if round_rules.phase == BallisticRoundRules.Phase.BUY:
		# Only environmental deaths are possible before combat: reset the player.
		var player := players[victim_id]
		player.respawn(round_spawns.get(victim_id, player.global_transform), 0.0)
		abilities[victim_id].reapply_passives()
		return
	if round_rules.phase != BallisticRoundRules.Phase.COMBAT:
		return
	if is_enemy_player_kill(victim_id, source_id):
		if economy.award(source_id, ballistic.player_kill_reward, "kill:%d:%d" % [round_index, victim_id], "Eliminated P%d" % victim_id):
			abilities[source_id].on_player_kill()
			if bounty.claim(source_id, victim_id):
				economy.award(source_id, ballistic.bounty_bonus, "bounty:%d:%d" % [round_index, source_id], "Bounty on P%d" % victim_id)
				_feed("P%d claimed the bounty on P%d" % [source_id, victim_id])
		_feed("P%d eliminated P%d" % [source_id, victim_id])
	elif LocalCombatService.is_npc_id(source_id):
		_feed("A neutral sentry eliminated P%d" % victim_id)
	else:
		_feed("P%d was eliminated" % victim_id)


func is_enemy_player_kill(victim_id: int, source_id: int) -> bool:
	return players.has(source_id) and players.has(victim_id) and source_id != victim_id and players[source_id].team_id != players[victim_id].team_id


func _on_npc_died(npc_id: int, source_id: int, _weapon_id: StringName) -> void:
	if not rules.active or round_rules.phase != BallisticRoundRules.Phase.COMBAT or not players.has(source_id):
		return
	if economy.award(source_id, ballistic.neutral_kill_reward, "npc:%d:%d" % [round_rules.round_number, npc_id], "Neutral sentry"):
		_feed("P%d destroyed a neutral sentry" % source_id)


# --- Shop -----------------------------------------------------------------

func _on_shop_input(player_id: int, action: StringName) -> void:
	if not players.has(player_id) or shop.items.is_empty():
		return
	match action:
		&"up":
			shop_index[player_id] = wrapi(shop_index[player_id] - 1, 0, shop.items.size())
		&"down":
			shop_index[player_id] = wrapi(shop_index[player_id] + 1, 0, shop.items.size())
		&"buy":
			try_purchase(player_id, shop.items[shop_index[player_id]]["id"])
		&"swap":
			if round_rules.phase == BallisticRoundRules.Phase.BUY:
				abilities[player_id].swap_slots()
				shop_message[player_id] = "Ability slots swapped"


func try_purchase(player_id: int, item_id: StringName) -> StringName:
	if not players.has(player_id):
		return BallisticShop.ERR_UNKNOWN
	var player := players[player_id]
	var buyer := {
		"phase_ok": rules.active and round_rules.phase == BallisticRoundRules.Phase.BUY,
		"in_zone": _in_buy_area(player_id, player.global_position),
		"alive": player.health.alive and not player.health.downed,
		"credits": economy.get_credits(player_id),
		"owned_weapons": owned_weapons.get(player_id, []),
		"abilities": abilities.get(player_id),
	}
	var result := shop.validate(item_id, buyer)
	if result == BallisticShop.OK:
		var item := shop.find(item_id)
		if not economy.try_spend(player_id, int(item["price"]), "Bought " + String(item["label"])):
			result = BallisticShop.ERR_FUNDS
		elif item["kind"] == &"weapon":
			owned_weapons[player_id].append(int(item["slot"]))
			player.inventory.allowed_slots.assign(owned_weapons[player_id])
			player.inventory.force_equip(int(item["slot"]))
		else:
			abilities[player_id].grant(item_id)
	var label: String = shop.find(item_id).get("label", String(item_id))
	shop_message[player_id] = (label + " purchased") if result == BallisticShop.OK else BallisticShop.MESSAGES.get(result, String(result))
	purchase_attempted.emit(player_id, item_id, result)
	return result


func _in_buy_area(player_id: int, position: Vector3) -> bool:
	if not players.has(player_id) or host == null:
		return false
	var spawn: Transform3D = round_spawns.get(player_id, players[player_id].global_transform)
	var zones: Array = host.buy_zones.get(players[player_id].team_id, [])
	# Use authored zones when the round spawn is inside one; otherwise a radius
	# around the spawn so a misplaced zone can never lock a player in place.
	if not zones.is_empty() and ZoneUtil.contains_any(zones, spawn.origin):
		return ZoneUtil.contains_any(zones, position, 0.25)
	return Vector2(position.x - spawn.origin.x, position.z - spawn.origin.z).length() <= ballistic.fallback_leash_radius


# --- Presentation (read-only) ----------------------------------------------

func view_transform(slot: int) -> Transform3D:
	var player := players[slot]
	if player.health.alive:
		return player.aim.global_transform
	for id in _sorted_ids():
		var mate := players[id]
		if id != slot and mate.team_id == player.team_id and mate.health.alive:
			# Over-the-shoulder spectate; the teammate's own viewmodel stays hidden.
			var t := mate.aim.global_transform
			t.origin += t.basis.z * 2.6 + Vector3.UP * 0.6
			return t
	return player.aim.global_transform


func spectating(slot: int) -> int:
	var player := players[slot]
	if player.health.alive:
		return 0
	for id in _sorted_ids():
		if id != slot and players[id].team_id == player.team_id and players[id].health.alive:
			return id
	return 0


func _feed(text: String) -> void:
	kill_feed.append({"text": text, "age": 0.0})
	while kill_feed.size() > 4:
		kill_feed.pop_front()


func _age_feed(delta: float) -> void:
	var kept: Array[Dictionary] = []
	for entry in kill_feed:
		entry["age"] = float(entry["age"]) + delta
		if float(entry["age"]) < FEED_SECONDS:
			kept.append(entry)
	kill_feed = kept


func hud_snapshot(slot: int) -> Dictionary:
	var player := players[slot]
	var state := abilities[slot]
	var target := bounty.get_target(slot)
	var slots: Array[Dictionary] = []
	for i in 2:
		var id := state.active_slots[i]
		var def := state.definition(id) if id != &"" else null
		slots.append({
			"id": id,
			"label": def.short_name if def != null else "—",
			"cooldown": state.cooldown_left(id) if id != &"" else 0.0,
		})
	var passives: PackedStringArray = []
	for id in state.owned_passives():
		passives.append(state.definition(id).short_name)
	var items: Array[Dictionary] = []
	for item in shop.items:
		var owned := false
		if item["kind"] == &"weapon":
			owned = owned_weapons.get(slot, []).has(item["slot"])
		else:
			owned = state.owns(item["id"])
		items.append({"label": item["label"], "price": item["price"], "owned": owned, "affordable": economy.get_credits(slot) >= int(item["price"])})
	var reveal := ""
	if target > 0 and ballistic.bounty_reveal_interval > 0.0 and round_rules.phase == BallisticRoundRules.Phase.COMBAT and players.has(target) and players[target].health.alive:
		if fmod(round_rules.combat_elapsed, ballistic.bounty_reveal_interval) < ballistic.bounty_reveal_duration:
			reveal = _approximate_direction(player.global_position, players[target].global_position)
	var feed: PackedStringArray = []
	for entry in kill_feed:
		feed.append(entry["text"])
	return {
		"phase": round_rules.phase,
		"time_left": round_rules.phase_remaining,
		"round": round_rules.round_number,
		"wins": round_rules.team_wins.duplicate(),
		"rounds_to_win": ballistic.rounds_to_win,
		"team": player.team_id,
		"credits": economy.get_credits(slot),
		"bounty_target": target,
		"bounty_reward": ballistic.bounty_bonus,
		"bounty_claimed": bounty.is_claimed(slot),
		"bounty_target_alive": players.has(target) and players[target].health.alive,
		"bounty_reveal": reveal,
		"slots": slots,
		"passives": passives,
		"phased": state.is_phased(),
		"downed": player.health.downed,
		"revive_left": player.health.revive_remaining,
		"alive": player.health.alive,
		"spectating": spectating(slot),
		"shop_items": items,
		"shop_index": shop_index.get(slot, 0),
		"shop_message": shop_message.get(slot, ""),
		"in_buy_zone": _in_buy_area(slot, player.global_position),
		"last_winner": round_rules.last_round_winner,
		"last_reason": round_rules.last_round_reason,
		"npcs_alive": director.alive_count() if is_instance_valid(director) else 0,
		"feed": feed,
	}


static func _approximate_direction(from: Vector3, to: Vector3) -> String:
	var diff := to - from
	var names := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var angle := fposmod(atan2(diff.x, -diff.z), TAU)
	var index := int(round(angle / (TAU / 8.0))) % 8
	# Rounded to 5 m so the reveal stays approximate.
	return "~%d m %s" % [int(round(Vector2(diff.x, diff.z).length() / 5.0)) * 5, names[index]]
