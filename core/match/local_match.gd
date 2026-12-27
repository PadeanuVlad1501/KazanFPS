class_name LocalMatch
extends Node3D
signal match_finished(winner_id: int)
signal score_changed(player_id: int, score: int)
signal team_score_changed(team_id: int, score: int)
var rules := MatchRules.new()
var combat: LocalCombatService
var players: Dictionary[int, KazanPlayer] = {}
var respawn_timers: Dictionary[int, float] = {}
var arena: MatchArena
var projectiles: Node3D
var audio_listener: AudioListener3D
var movement := MovementSettings.new()
var _reported_finished: bool = false
const COLORS: Array[Color] = [Color(0.28, 0.68, 0.96), Color(0.99, 0.38, 0.27), Color(0.48, 0.86, 0.40), Color(0.87, 0.55, 0.94)]

func initialize(registry: DeviceRegistry, teams: Dictionary[int, int], loadouts: Dictionary[int, int], settings: MatchSettings) -> bool:
	if not registry.all_connected() or not rules.start(registry.slot_ids(), teams, settings):
		return false
	arena = _create_arena(settings)
	if arena == null:
		return false
	add_child(arena)
	projectiles = Node3D.new()
	projectiles.name = "Projectiles"
	add_child(projectiles)
	combat = LocalCombatService.new()
	combat.rules = rules
	add_child(combat)
	combat.accepting_damage = true
	for id in registry.slot_ids():
		var team: int = teams.get(id, 0)
		var player := KazanPlayer.new()
		player.name = "Player%d" % id
		player.slot_id = id
		player.team_id = team
		player.player_color = COLORS[team - 1] if settings.is_team_mode() else COLORS[id - 1]
		player.input = PlayerInputAdapter.new(registry.get_device(id), movement)
		player.settings = movement
		add_child(player)
		var spawn := choose_spawn(player)
		if spawn == -1:
			return false
		player.global_transform = arena.spawn_points[spawn]
		players[id] = player
		combat.players[id] = player
		var ctx := LocalWeaponContext.new()
		ctx.owner = player
		ctx.combat = combat
		ctx.projectile_parent = projectiles
		player.aim_assist_query = combat.aim_factor
		player.health.regeneration_delay = settings.regeneration_delay
		player.health.regeneration_rate = settings.regeneration_rate
		player.initialize(ctx, loadouts.get(id, 2), settings.allow_placeholders, settings.spawn_protection)
		player.died.connect(_on_death)
	_setup_audio_listener()
	return true

## MapRegistry provides production defaults; core tests may explicitly request graybox.
func _create_arena(settings: MatchSettings) -> MatchArena:
	var map_id := MapRegistry.GRAYBOX if settings.use_graybox_fixture and settings.mode != MatchSettings.Mode.BALLISTIC else settings.map_id
	return MapRegistry.create_arena(map_id, settings.mode)

## Whether combat damage should be accepted (used when resuming from pause).
func damage_window_open() -> bool:
	return rules.active

## Camera transform for a split-screen tile; Ballistic overrides for spectating.
func view_transform(slot: int) -> Transform3D:
	return players[slot].aim.global_transform

func _setup_audio_listener() -> void:
	# One couch mix, not one duplicate listener per split-screen camera.
	get_viewport().audio_listener_enable_3d = true
	audio_listener = AudioListener3D.new()
	audio_listener.name = "SharedAudioListener"
	add_child(audio_listener)
	_update_audio_listener()
	audio_listener.make_current()

func _process(_delta: float) -> void:
	_update_audio_listener()

func _update_audio_listener() -> void:
	if not is_instance_valid(audio_listener):
		return
	var center := Vector3.ZERO
	var count := 0
	for player in players.values():
		if is_instance_valid(player) and player.health.alive:
			center += player.aim.global_position
			count += 1
	if count > 0:
		audio_listener.global_position = center / float(count)

func choose_spawn(player: KazanPlayer) -> int:
	var best_index := -1
	var best_score := -INF
	for index in range(arena.spawn_points.size()):
		var point := arena.spawn_points[index].origin
		var clear := true
		var min_distance := 100.0
		var visible_enemies := 0
		for other: KazanPlayer in players.values():
			if other == player or not other.health.alive:
				continue
			var distance := point.distance_to(other.global_position)
			if distance < 1.6:
				clear = false
				break
			min_distance = minf(min_distance, distance)
			if rules.settings.mode == MatchSettings.Mode.FFA or other.team_id != player.team_id:
				var origin := point + Vector3.UP * 1.3
				var target: Vector3 = other.global_position + Vector3.UP * (0.65 if other.crouched else 1.15)
				var obstruction := combat.ray_from(player, origin, target - origin, origin.distance_to(target) + 0.1)
				if int(obstruction.get("target_id", 0)) == other.slot_id:
					visible_enemies += 1
		if not clear or not _spawn_clear(player, point):
			continue
		var preference := 10.0 if rules.settings.mode == MatchSettings.Mode.TDM and arena.spawn_teams[index] == player.team_id else 0.0
		var score := min_distance + preference - float(visible_enemies) * 6.0
		if score > best_score:
			best_score = score
			best_index = index
	return best_index

func _spawn_clear(player: KazanPlayer, point: Vector3) -> bool:
	# A marker needs a nearby walkable support surface as well as standing
	# capsule clearance. Reject a misplaced/floating candidate on either map.
	var space := get_world_3d().direct_space_state
	var floor_query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .25, point - Vector3.UP * .30, 1)
	var floor_hit := space.intersect_ray(floor_query)
	if floor_hit.is_empty() or (floor_hit["normal"] as Vector3).y < cos(deg_to_rad(30.0)):
		return false
	var capsule := CapsuleShape3D.new()
	capsule.radius = KazanPlayer.RADIUS
	capsule.height = KazanPlayer.STAND_HEIGHT - 0.02
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * (KazanPlayer.STAND_HEIGHT / 2.0))
	query.collision_mask = 3
	query.exclude = [player.get_rid()]
	return space.intersect_shape(query, 1).is_empty()

func _on_death(victim_id: int, source_id: int, _weapon_id: StringName) -> void:
	if not rules.active:
		return
	if rules.record_kill(victim_id, source_id):
		score_changed.emit(source_id, rules.scores[source_id])
		if rules.settings.mode == MatchSettings.Mode.TDM:
			var team: int = rules.teams[source_id]
			team_score_changed.emit(team, rules.team_scores[team])
	if rules.active:
		respawn_timers[victim_id] = rules.settings.respawn_delay
		players[victim_id].death_left = rules.settings.respawn_delay
	else:
		_finish()

func _physics_process(delta: float) -> void:
	if not rules.active:
		return
	rules.tick(delta)
	if not rules.active:
		_finish()
		return
	for id in respawn_timers.keys():
		var player := players[id]
		var remaining := maxf(0.0, respawn_timers[id] - delta)
		respawn_timers[id] = remaining
		player.death_left = remaining
		if remaining <= 0.0:
			var spawn := choose_spawn(player)
			if spawn >= 0:
				respawn_timers.erase(id)
				player.respawn(arena.spawn_points[spawn], rules.settings.spawn_protection)

func _finish() -> void:
	if _reported_finished:
		return
	_reported_finished = true
	combat.accepting_damage = false
	for player in players.values():
		player.sim_enabled = false
		player.flush_actions()
	for projectile in projectiles.get_children():
		projectile.queue_free()
	match_finished.emit(rules.winner_id)

func flush_actions() -> void:
	for player in players.values():
		player.flush_actions()

func feed(event: InputEvent, slot: int) -> void:
	if players.has(slot):
		players[slot].input.feed(event)
