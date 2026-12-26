class_name KazanPlayer
extends CharacterBody3D
signal died(victim_id: int, source_id: int, weapon_id: StringName)
var slot_id: int = 1
var team_id: int = 0
var player_color: Color = Color.CORNFLOWER_BLUE
var input: PlayerInputAdapter
var settings: MovementSettings = MovementSettings.new()
var health: HealthComponent
var inventory: WeaponInventory
var aim: Node3D
var visual: Node3D
var collider: CollisionShape3D
var capsule: CapsuleShape3D
var mods := WeaponModifiers.new()
var ads_fov: float = 75.0
var aim_assist_query: Callable
var crouched: bool = false
var slide_left: float = 0.0
var slide_lock: float = 0.0
var slide_direction: Vector3 = Vector3.ZERO
var death_left: float = 0.0
var hit_marker_left: float = 0.0
var sim_enabled: bool = true
## Ballistic-only runtime ability state; null in FFA/TDM (no behavior change).
var abilities: PlayerAbilities = null
var _initialized: bool = false
const STAND_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 1.1
const RADIUS: float = 0.35

func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	floor_snap_length = 0.22
	capsule = CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = STAND_HEIGHT
	collider = CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = STAND_HEIGHT * 0.5
	add_child(collider)
	visual = Node3D.new()
	visual.name = "BodyVisual"
	add_child(visual)
	_build_body()
	aim = Node3D.new()
	aim.name = "AimPivot"
	aim.position.y = 1.6
	add_child(aim)
	inventory = WeaponInventory.new()
	aim.add_child(inventory)
	health = HealthComponent.new()
	health.player_id = slot_id
	add_child(health)
	health.died.connect(_on_died)
	health.went_down.connect(_on_downed)
	health.revived.connect(_on_revived)
	inventory.weapon_changed.connect(_on_weapon_changed)

func _build_body() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = player_color
	material.roughness = 1.0
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.14, 0.17, 0.19)
	dark.roughness = 1.0
	_piece(Vector3(0, 1.1, 0), Vector3(0.64, 0.66, 0.4), material)
	_piece(Vector3(0, 1.6, 0), Vector3(0.4, 0.36, 0.4), dark)
	_piece(Vector3(-0.2, 0.42, 0), Vector3(0.25, 0.77, 0.33), dark)
	_piece(Vector3(0.2, 0.42, 0), Vector3(0.25, 0.77, 0.33), dark)
	_piece(Vector3(-0.43, 1.05, 0), Vector3(0.18, 0.6, 0.25), material)
	_piece(Vector3(0.43, 1.05, 0), Vector3(0.18, 0.6, 0.25), material)

func _piece(at: Vector3, size: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	box.material = material
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.position = at
	mesh.layers = 1 << slot_id
	visual.add_child(mesh)

func initialize(ctx: WeaponContext, initial_slot: int, placeholders: bool, protection: float) -> void:
	inventory.initialize(ctx, initial_slot, placeholders)
	mods = inventory.get_modifiers()
	health.reset_for_spawn(mods, protection)
	_initialized = true

func _on_weapon_changed(_slot: int, new_mods: WeaponModifiers) -> void:
	mods = new_mods
	health.replace_modifiers(mods)
	if input != null:
		input.flush()

func _on_died(victim: int, source: int, weapon: StringName) -> void:
	velocity = Vector3.ZERO
	hit_marker_left = 0.0
	if abilities != null:
		abilities.cancel_transient()
	inventory.on_death()
	visual.visible = false
	visual.rotation = Vector3.ZERO
	collider.set_deferred("disabled", true)
	if input != null:
		input.flush()
	died.emit(victim, source, weapon)

## Ballistic self-revive: vulnerable, immobile and unable to attack.
func _on_downed(_victim: int, _source: int, _weapon: StringName) -> void:
	velocity = Vector3(0.0, minf(velocity.y, 0.0), 0.0)
	if abilities != null:
		abilities.cancel_transient()
	flush_actions()
	slide_left = 0.0
	crouched = true
	_set_height(CROUCH_HEIGHT)
	visual.rotation.x = deg_to_rad(-55.0)

func _on_revived(_victim: int) -> void:
	visual.rotation = Vector3.ZERO
	if _can_stand():
		crouched = false
		_set_height(STAND_HEIGHT)
	if input != null:
		input.flush()

func respawn(at: Transform3D, protection: float) -> void:
	global_transform = at
	velocity = Vector3.ZERO
	crouched = false
	slide_left = 0.0
	slide_lock = 0.0
	_set_height(STAND_HEIGHT)
	aim.rotation.x = 0.0
	ads_fov = 75.0
	hit_marker_left = 0.0
	visual.visible = true
	visual.rotation = Vector3.ZERO
	collider.set_deferred("disabled", false)
	inventory.reset_for_spawn()
	mods = inventory.get_modifiers()
	health.reset_for_spawn(mods, protection)
	if input != null:
		input.flush()

func flush_actions() -> void:
	if input != null:
		input.flush()
	if inventory != null:
		inventory.cancel_actions()
	ads_fov = 75.0

func _speed(override_value: float, base: float) -> float:
	return override_value if override_value >= 0.0 else base

func _can_stand() -> bool:
	if not is_inside_tree():
		return false
	var stand_shape := CapsuleShape3D.new()
	stand_shape.radius = RADIUS
	stand_shape.height = STAND_HEIGHT - 0.02
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = stand_shape
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (STAND_HEIGHT * 0.5 + 0.025))
	query.exclude = [get_rid()]
	query.collision_mask = 3
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _set_height(height: float) -> void:
	capsule.height = height
	collider.position.y = height / 2.0
	aim.position.y = height - 0.2
	visual.scale.y = height / STAND_HEIGHT

func _physics_process(delta: float) -> void:
	if not _initialized or not sim_enabled:
		return
	inventory.tick(delta)
	hit_marker_left = maxf(0.0, hit_marker_left - delta)
	if not health.alive:
		return
	health.tick(delta)
	if not health.alive:
		return
	var frame := input.sample(delta) if input != null else InputFrame.new()
	var extras := input.sample_extras() if input != null else AbilityInputFrame.new()
	if abilities != null:
		abilities.tick(delta)
		if not health.downed:
			abilities.handle_input(frame, extras)
	if health.downed:
		_downed_step(frame, delta)
		return
	var look := frame.look
	if input != null and input.device >= 0 and aim_assist_query.is_valid() and not look.is_zero_approx():
		look *= float(aim_assist_query.call(self, settings.aim_assist))
	rotate_y(deg_to_rad(-look.x * settings.yaw_rate * delta))
	aim.rotation.x = clampf(aim.rotation.x - deg_to_rad(look.y * settings.pitch_rate * delta), deg_to_rad(-85), deg_to_rad(85))
	var sprint_speed := _speed(mods.sprint_speed_override, settings.sprint_speed)
	var grounded := is_on_floor()
	if grounded and abilities != null:
		abilities.on_grounded()
	slide_lock = maxf(0.0, slide_lock - delta)
	if frame.crouch_pressed:
		if not crouched:
			crouched = true
			if frame.sprint_held and grounded and slide_lock <= 0.0 and frame.move.length() > 0.25:
				slide_left = settings.slide_duration
				slide_lock = settings.slide_reuse
				slide_direction = (transform.basis * Vector3(frame.move.x, 0.0, -frame.move.y)).normalized()
			_set_height(CROUCH_HEIGHT)
		elif _can_stand():
			crouched = false
			slide_left = 0.0
			_set_height(STAND_HEIGHT)
	# A slide may be cancelled into a jump only when the standing capsule fits.
	# Preserve its reuse timer and normal crouch toggle/ceiling rules.
	if slide_left > 0.0 and grounded and frame.jump_pressed and _can_stand():
		slide_left = 0.0
		crouched = false
		_set_height(STAND_HEIGHT)
	elif not grounded:
		slide_left = 0.0
	var wish := (transform.basis * Vector3(frame.move.x, 0.0, -frame.move.y)).limit_length(1.0)
	var target_speed := _speed(mods.walk_speed_override, settings.walk_speed)
	if crouched:
		target_speed = _speed(mods.crouch_speed_override, settings.crouch_speed)
	elif frame.sprint_held:
		target_speed = sprint_speed
	if slide_left > 0.0:
		wish = slide_direction
		target_speed = lerpf(target_speed, sprint_speed * 1.15, slide_left / settings.slide_duration)
		slide_left = maxf(0.0, slide_left - delta)
	var desired := wish * target_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var acceleration := settings.air_acceleration
	if grounded:
		# Vector acceleration keeps diagonals consistent. Scale ground
		# response for faster loadouts, not their already-defined speed cap.
		var response_scale := maxf(1.0, sprint_speed / maxf(0.01, settings.sprint_speed))
		var braking := desired.is_zero_approx() or horizontal.dot(desired) < 0.0
		acceleration = (settings.braking if braking else settings.acceleration) * response_scale
	horizontal = horizontal.move_toward(desired, acceleration * delta)
	if abilities != null:
		horizontal = abilities.shape_horizontal(horizontal, desired)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if grounded:
		if frame.jump_pressed and not crouched:
			velocity.y = settings.jump_speed
		else:
			velocity.y = -0.1
	elif abilities != null and frame.jump_pressed and abilities.try_air_jump(settings.jump_speed):
		pass
	else:
		velocity.y -= settings.gravity * delta * (abilities.gravity_scale() if abilities != null else 1.0)
	var before := global_position
	if abilities != null:
		abilities.finalize_velocity(delta)
	move_and_slide()
	if abilities != null:
		abilities.after_move(frame, delta, before)
	if global_position.y < -10.0:
		health.environmental_death()
		return
	if abilities == null:
		inventory.process_frame(frame, delta)
	else:
		inventory.process_frame(abilities.filter_weapon_frame(frame), delta)
		abilities.after_weapon_step()

func _downed_step(frame: InputFrame, delta: float) -> void:
	# Look only; no movement, weapons or abilities while the revive channels.
	rotate_y(deg_to_rad(-frame.look.x * settings.yaw_rate * delta))
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = -0.1 if is_on_floor() else velocity.y - settings.gravity * delta
	move_and_slide()
	if global_position.y < -10.0:
		health.environmental_death()
