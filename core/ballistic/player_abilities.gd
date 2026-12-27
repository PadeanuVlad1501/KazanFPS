class_name PlayerAbilities
extends RefCounted
## Per-player Ballistic runtime ability state. Created only by BallisticMatch,
## so FFA/TDM players keep `abilities == null` and are unaffected. Cooldowns and
## durations advance only through tick() (simulation time; pause freezes them).

const WALLRUN_GROUP: StringName = &"ballistic_wallrun_surface"

var catalog: AbilityCatalog
var player: KazanPlayer
var owned: Dictionary[StringName, bool] = {}
## Two configurable active slots (L1/R1 or Q/E). &"" = empty.
var active_slots: Array[StringName] = [&"", &""]
var cooldowns: Dictionary[StringName, float] = {}
var default_max_hp: float = 100.0

## Phase gates written by the match.
var buy_phase: bool = false
var combat_enabled: bool = false
## func(position: Vector3) -> bool; true while inside the allowed buy area.
var leash_check: Callable
## func(player_id: int, action: StringName) -> void; buy-phase shop input.
var shop_handler: Callable

var air_jumps_left: int = 0
var dash_remaining: float = 0.0
var dash_velocity: Vector3 = Vector3.ZERO
var wallrun_remaining: float = 0.0
var wall_normal: Vector3 = Vector3.ZERO
var wallrun_chain: int = 0
var last_wall_normal: Vector3 = Vector3.ZERO
var wallrun_guard: float = 0.0
var phase_remaining: float = 0.0
var kill_reload_window: float = 0.0
var reload_boosts: int = 0
var decoys: Array[Node3D] = []
var _was_reloading: bool = false
var _last_move: Vector2 = Vector2.ZERO
var _phase_visual: bool = false


func _init(ability_catalog: AbilityCatalog, owner: KazanPlayer = null) -> void:
	catalog = ability_catalog
	player = owner
	if player != null and player.health != null:
		default_max_hp = player.health.max_base_hp


func definition(id: StringName) -> AbilityDefinition:
	return catalog.get_ability(id) if catalog != null else null


func owns(id: StringName) -> bool:
	return owned.get(id, false)


func owned_passives() -> Array[StringName]:
	var result: Array[StringName] = []
	for id in owned:
		var def := definition(id)
		if def != null and not def.active:
			result.append(id)
	return result


func can_grant(id: StringName) -> StringName:
	var def := definition(id)
	if def == null:
		return BallisticShop.ERR_UNKNOWN
	if owns(id):
		return BallisticShop.ERR_OWNED
	if def.active and not active_slots.has(&""):
		return BallisticShop.ERR_SLOTS
	return BallisticShop.OK


func grant(id: StringName) -> bool:
	if can_grant(id) != BallisticShop.OK:
		return false
	var def := definition(id)
	owned[id] = true
	if def.active:
		active_slots[active_slots.find(&"")] = id
		cooldowns[id] = 0.0
	else:
		_apply_passive(def)
	return true


func _apply_passive(def: AbilityDefinition) -> void:
	match def.id:
		AbilityCatalog.DOUBLE_JUMP:
			air_jumps_left = int(def.amount)
	if player == null or player.health == null:
		return
	var hp := player.health
	match def.id:
		AbilityCatalog.EXTRA_HEALTH:
			# Absolute, not incremental: one purchase per round can never stack.
			hp.max_base_hp = default_max_hp + def.amount
			hp.base_hp = minf(hp.base_hp + def.amount, hp.max_base_hp)
			hp.health_changed.emit(hp.base_hp, hp.bonus_hp)
		AbilityCatalog.SELF_REVIVE:
			hp.revive_available = true
			hp.revive_channel = def.duration
			hp.revive_hp = def.amount


func swap_slots() -> void:
	active_slots = [active_slots[1], active_slots[0]]


## Re-applies owned passive effects after an in-round respawn (buy-phase mishap).
func reapply_passives() -> void:
	for id in owned:
		var def := definition(id)
		if def != null and not def.active:
			_apply_passive(def)


func cooldown_left(id: StringName) -> float:
	return cooldowns.get(id, 0.0)


## Round boundary / rematch: purchases last one round by default.
func reset_round() -> void:
	_end_phase()
	_end_wallrun()
	wallrun_guard = 0.0
	dash_remaining = 0.0
	dash_velocity = Vector3.ZERO
	owned.clear()
	active_slots = [&"", &""]
	cooldowns.clear()
	kill_reload_window = 0.0
	_was_reloading = false
	air_jumps_left = 0
	wallrun_chain = 0
	last_wall_normal = Vector3.ZERO
	clear_decoys()
	if player != null and player.health != null:
		player.health.max_base_hp = default_max_hp
		player.health.revive_available = false


func clear_decoys() -> void:
	for decoy in decoys:
		if is_instance_valid(decoy):
			decoy.queue_free()
	decoys.clear()


## Lifecycle: death, round end. Clears transient effects, keeps purchases.
func cancel_transient() -> void:
	_end_phase()
	_end_wallrun()
	dash_remaining = 0.0
	dash_velocity = Vector3.ZERO
	kill_reload_window = 0.0


func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	for id in cooldowns:
		cooldowns[id] = maxf(0.0, cooldowns[id] - delta)
	wallrun_guard = maxf(0.0, wallrun_guard - delta)
	kill_reload_window = maxf(0.0, kill_reload_window - delta)
	if phase_remaining > 0.0:
		phase_remaining = maxf(0.0, phase_remaining - delta)
		if phase_remaining <= 0.0:
			_end_phase()
	var live: Array[Node3D] = []
	for decoy in decoys:
		if is_instance_valid(decoy) and not decoy.is_queued_for_deletion():
			live.append(decoy)
	decoys = live


func handle_input(frame: InputFrame, extras: AbilityInputFrame) -> void:
	_last_move = frame.move
	if buy_phase:
		if shop_handler.is_valid() and player != null:
			if extras.shop_up:
				shop_handler.call(player.slot_id, &"up")
			if extras.shop_down:
				shop_handler.call(player.slot_id, &"down")
			if extras.shop_buy:
				shop_handler.call(player.slot_id, &"buy")
			if extras.shop_swap:
				shop_handler.call(player.slot_id, &"swap")
		return
	if extras.ability_1_pressed:
		try_activate(0)
	if extras.ability_2_pressed:
		try_activate(1)


func try_activate(index: int) -> bool:
	if not combat_enabled or index < 0 or index > 1 or is_phased():
		return false
	var id := active_slots[index]
	if id == &"" or cooldown_left(id) > 0.0:
		return false
	if player != null and (player.health == null or not player.health.alive or player.health.downed):
		return false
	var def := definition(id)
	if def == null:
		return false
	var ok := false
	match id:
		AbilityCatalog.DASH:
			ok = _start_dash(def)
		AbilityCatalog.PHASE_SHIFT:
			ok = _start_phase(def)
		AbilityCatalog.DECOY:
			ok = _spawn_decoy(def)
	if ok:
		cooldowns[id] = def.cooldown
	return ok


func is_phased() -> bool:
	return phase_remaining > 0.0


func is_dashing() -> bool:
	return dash_remaining > 0.0


func is_wallrunning() -> bool:
	return wallrun_remaining > 0.0


# --- Dash ---------------------------------------------------------------

func _start_dash(def: AbilityDefinition) -> bool:
	var direction := Vector3.FORWARD
	if player != null:
		direction = player.global_basis * Vector3(_last_move.x, 0.0, -_last_move.y)
		direction.y = 0.0
		if direction.length() < 0.2:
			direction = -player.global_basis.z
			direction.y = 0.0
	direction = direction.normalized() if not direction.is_zero_approx() else Vector3.FORWARD
	dash_velocity = direction * def.speed
	dash_remaining = def.duration
	_end_wallrun()
	return true


# --- Phase shift ----------------------------------------------------------

func _start_phase(def: AbilityDefinition) -> bool:
	phase_remaining = def.duration
	if player != null:
		player.flush_actions()
	_set_phase_visual(true)
	return true


func _end_phase() -> void:
	var was := phase_remaining > 0.0 or _phase_visual
	phase_remaining = 0.0
	_set_phase_visual(false)
	if was and player != null and player.input != null:
		# Require fresh attack edges after phasing.
		player.input.flush()


func _set_phase_visual(on: bool) -> void:
	_phase_visual = on
	if player == null or not is_instance_valid(player.visual):
		return
	_set_transparency(player.visual, 0.7 if on else 0.0)


static func _set_transparency(node: Node, value: float) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).transparency = value
	for child in node.get_children():
		_set_transparency(child, value)


# --- Decoy --------------------------------------------------------------

func _spawn_decoy(def: AbilityDefinition) -> bool:
	if player == null:
		return true
	var parent: Node3D = null
	if player.inventory != null and player.inventory.context != null:
		parent = player.inventory.context.get_projectile_parent()
	if not is_instance_valid(parent):
		return false
	var decoy := BallisticDecoy.new()
	var forward := -player.global_basis.z
	forward.y = 0.0
	decoy.configure(player.slot_id, player.visual, forward.normalized(), def.speed, def.duration)
	parent.add_child(decoy)
	decoy.global_transform = Transform3D(Basis(Vector3.UP, player.global_rotation.y), player.global_position)
	decoys.append(decoy)
	return true


# --- Movement hooks (called by KazanPlayer only when abilities != null) ----

func on_grounded() -> void:
	var jump := definition(AbilityCatalog.DOUBLE_JUMP)
	air_jumps_left = int(jump.amount) if owns(AbilityCatalog.DOUBLE_JUMP) and jump != null else 0
	wallrun_chain = 0
	last_wall_normal = Vector3.ZERO
	_end_wallrun()


func try_air_jump(jump_speed: float) -> bool:
	if player == null or not combat_enabled and not buy_phase:
		return false
	if is_wallrunning():
		var def := definition(AbilityCatalog.WALLRUN)
		var push := wall_normal * (def.speed if def != null else 6.0)
		player.velocity.x += push.x
		player.velocity.z += push.z
		player.velocity.y = jump_speed
		_end_wallrun()
		return true
	if owns(AbilityCatalog.DOUBLE_JUMP) and air_jumps_left > 0:
		air_jumps_left -= 1
		player.velocity.y = jump_speed
		return true
	return false


func gravity_scale() -> float:
	if is_dashing():
		return 0.0
	if is_wallrunning():
		return 0.15
	return 1.0


func shape_horizontal(horizontal: Vector3, desired: Vector3) -> Vector3:
	if is_dashing():
		return dash_velocity
	if is_wallrunning():
		var along := horizontal - wall_normal * horizontal.dot(wall_normal)
		var wish := desired - wall_normal * desired.dot(wall_normal)
		if wish.length() > along.length():
			along = wish
		# Gentle push into the wall keeps contact without gaining height.
		return along - wall_normal * 1.5
	return horizontal


## After gravity/jump, before move_and_slide.
func finalize_velocity(delta: float) -> void:
	if player == null:
		return
	if is_dashing():
		player.velocity.y = 0.0
		dash_remaining = maxf(0.0, dash_remaining - delta)
	if is_wallrunning():
		# No climbing: never gain height while attached.
		player.velocity.y = clampf(player.velocity.y, -1.5, 1.0)


func after_move(frame: InputFrame, delta: float, before: Vector3) -> void:
	if player == null:
		return
	if buy_phase and leash_check.is_valid() and not bool(leash_check.call(player.global_position)):
		player.global_position = Vector3(before.x, player.global_position.y, before.z)
		player.velocity.x = 0.0
		player.velocity.z = 0.0
	if player.is_on_floor():
		on_grounded()
		return
	if is_wallrunning():
		wallrun_remaining = maxf(0.0, wallrun_remaining - delta)
		var touching := _eligible_wall_normal()
		if wallrun_remaining <= 0.0 or touching.is_zero_approx() or frame.move.length() < 0.1:
			_end_wallrun()
		else:
			wall_normal = touching
		return
	if not owns(AbilityCatalog.WALLRUN) or not combat_enabled or wallrun_guard > 0.0 or frame.move.length() < 0.3:
		return
	var def := definition(AbilityCatalog.WALLRUN)
	if def == null or wallrun_chain >= maxi(1, int(def.amount)):
		return
	var normal := _eligible_wall_normal()
	if normal.is_zero_approx():
		return
	if not last_wall_normal.is_zero_approx() and normal.dot(last_wall_normal) > 0.7:
		return
	# Must be travelling along the wall, not straight into it.
	var horizontal := Vector3(player.velocity.x, 0.0, player.velocity.z)
	if (horizontal - normal * horizontal.dot(normal)).length() < 2.0:
		return
	wall_normal = normal
	wallrun_remaining = def.duration
	wallrun_chain += 1
	last_wall_normal = normal
	player.velocity.y = minf(player.velocity.y, 1.0)


func _end_wallrun() -> void:
	if wallrun_remaining > 0.0:
		var def := definition(AbilityCatalog.WALLRUN)
		wallrun_guard = def.cooldown if def != null else 0.4
	wallrun_remaining = 0.0
	wall_normal = Vector3.ZERO


func _eligible_wall_normal() -> Vector3:
	for i in player.get_slide_collision_count():
		var collision := player.get_slide_collision(i)
		var normal := collision.get_normal()
		if absf(normal.y) > 0.35:
			continue
		if is_wallrun_surface(collision.get_collider()):
			return Vector3(normal.x, 0.0, normal.z).normalized()
	return _probe_wall()


## Short side/forward rays so a player skimming a wall (not pushing into it)
## can still attach. Only world geometry (layer 1) tagged as runnable counts.
func _probe_wall() -> Vector3:
	if not player.is_inside_tree():
		return Vector3.ZERO
	var space := player.get_world_3d().direct_space_state
	var chest := player.global_position + Vector3.UP * 1.0
	var basis := player.global_basis
	var directions: Array[Vector3] = [basis.x, -basis.x, -basis.z]
	if not wall_normal.is_zero_approx():
		directions.push_front(-wall_normal)
	for direction in directions:
		var flat := Vector3(direction.x, 0.0, direction.z).normalized()
		var query := PhysicsRayQueryParameters3D.create(chest, chest + flat * (KazanPlayer.RADIUS + 0.35), 1, [player.get_rid()])
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			continue
		var normal: Vector3 = hit["normal"]
		if absf(normal.y) <= 0.35 and is_wallrun_surface(hit.get("collider")):
			return Vector3(normal.x, 0.0, normal.z).normalized()
	return Vector3.ZERO


static func is_wallrun_surface(collider: Object) -> bool:
	if not collider is Node:
		return false
	var node := collider as Node
	if node.is_in_group(WALLRUN_GROUP):
		return true
	return node.get_parent() != null and node.get_parent().is_in_group(WALLRUN_GROUP)


# --- Weapon-facing passives ---------------------------------------------

func filter_weapon_frame(frame: InputFrame) -> InputFrame:
	if not is_phased():
		return frame
	var safe := InputFrame.new()
	safe.move = frame.move
	safe.look = frame.look
	safe.sprint_held = frame.sprint_held
	return safe


## Called once per credited enemy player kill (never for neutral kills).
func on_player_kill() -> void:
	var reload := definition(AbilityCatalog.KILL_RELOAD)
	if owns(AbilityCatalog.KILL_RELOAD) and reload != null:
		# Refresh, never stack: one pending boost at most.
		kill_reload_window = reload.duration
		_was_reloading = _active_reloading()
	var steal := definition(AbilityCatalog.LIFESTEAL)
	if owns(AbilityCatalog.LIFESTEAL) and steal != null and player != null and player.health != null:
		player.health.heal(steal.amount)


func after_weapon_step() -> void:
	if kill_reload_window <= 0.0 or player == null:
		return
	var reloading := _active_reloading()
	if reloading and not _was_reloading:
		var def := definition(AbilityCatalog.KILL_RELOAD)
		var weapon := player.inventory.get_active()
		# Optional duck-typed weapon hook; weapons without it simply get no boost.
		if def != null and weapon != null and weapon.has_method("scale_active_reload") and bool(weapon.call("scale_active_reload", clampf(1.0 - def.amount, 0.05, 1.0))):
			reload_boosts += 1
		kill_reload_window = 0.0
	_was_reloading = reloading


func _active_reloading() -> bool:
	if player == null or player.inventory == null:
		return false
	var weapon := player.inventory.get_active()
	return weapon != null and bool(weapon.get_hud_state().get("reloading", false))
