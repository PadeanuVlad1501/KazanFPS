class_name NeutralBot
extends CharacterBody3D
## Hostile neutral sentry for Ballistic's central courtyard. Attacks either
## team, patrols its zone, returns when a target leaves, and telegraphs every
## shot (aim is locked at wind-up start, so moving targets can dodge).
## Its target ID is stable and always > ID_BASE, never a player slot 1–4.
## All damage goes through LocalCombatService; it never counts as a team member.

signal died(target_id: int, source_id: int, weapon_id: StringName)

const ID_BASE: int = 100
const EYE_HEIGHT: float = 1.25
const RADIUS: float = 0.45
const HEIGHT: float = 1.5
const WEAPON_ID: StringName = &"neutral_bolt"
enum State { PATROL, ENGAGE, RETURN }

var target_id: int = 0
var settings: BallisticSettings
var combat: LocalCombatService
var zone: Area3D
var home: Vector3 = Vector3.ZERO
var effects_parent: Node3D
var health: HealthComponent
var state: State = State.PATROL
var active: bool = false
var target: KazanPlayer = null
var has_sight: bool = false
var lost_sight: float = 0.0
var attack_cooldown: float = 0.0
var telegraph_left: float = 0.0
var locked_direction: Vector3 = Vector3.ZERO
var path: PackedVector3Array = PackedVector3Array()
var path_index: int = 0
var patrol_wait: float = 0.0
var shots_fired: int = 0
var thinks: int = 0
var rng := RandomNumberGenerator.new()
var _eye: MeshInstance3D
var _eye_material: StandardMaterial3D
var _visual: Node3D


func configure(id: int, config: BallisticSettings, service: LocalCombatService, home_zone: Area3D, effects: Node3D) -> void:
	target_id = id
	settings = config
	combat = service
	zone = home_zone
	effects_parent = effects
	rng.seed = id * 7919


func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = HEIGHT
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = HEIGHT * 0.5
	add_child(shape)
	_build_visual()
	health = HealthComponent.new()
	health.player_id = target_id
	health.max_base_hp = settings.npc_health if settings != null else 60.0
	health.regeneration_rate = 0.0
	add_child(health)
	health.reset_for_spawn(WeaponModifiers.new(), 0.0)
	health.died.connect(_on_health_died)
	home = global_position


func _build_visual() -> void:
	_visual = Node3D.new()
	_visual.name = "SentryVisual"
	add_child(_visual)
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color(0.18, 0.19, 0.21)
	shell.roughness = 1.0
	var band := StandardMaterial3D.new()
	band.albedo_color = Color(0.95, 0.72, 0.18)
	band.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_piece(BoxMesh.new(), Vector3(0, 0.78, 0), Vector3(0.8, 0.75, 0.7), shell)
	_piece(BoxMesh.new(), Vector3(0, 0.78, 0), Vector3(0.84, 0.12, 0.74), band)
	_piece(BoxMesh.new(), Vector3(-0.24, 0.2, 0), Vector3(0.2, 0.4, 0.3), shell)
	_piece(BoxMesh.new(), Vector3(0.24, 0.2, 0), Vector3(0.2, 0.4, 0.3), shell)
	_piece(BoxMesh.new(), Vector3(0, 1.25, 0), Vector3(0.5, 0.3, 0.45), shell)
	_eye_material = StandardMaterial3D.new()
	_eye_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_eye_material.albedo_color = Color(0.3, 0.9, 1.0)
	var sphere := SphereMesh.new()
	sphere.radius = 0.11
	sphere.height = 0.22
	sphere.radial_segments = 8
	sphere.rings = 4
	_eye = _piece(sphere, Vector3(0, EYE_HEIGHT, -0.24), Vector3.ONE, _eye_material)


func _piece(mesh: PrimitiveMesh, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	if mesh is BoxMesh:
		(mesh as BoxMesh).size = size
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	node.layers = 1
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(node)
	return node


func eye_position() -> Vector3:
	return global_position + Vector3.UP * EYE_HEIGHT


func is_alive() -> bool:
	return health != null and health.alive


## Bounded decision step, called by NeutralDirector a few times per second.
func think(interval: float) -> void:
	if not active or not is_alive():
		return
	thinks += 1
	if target != null and not _valid_target(target):
		_drop_target()
	if target == null:
		target = _acquire_target()
		if target != null:
			state = State.ENGAGE
			lost_sight = 0.0
	if target != null:
		has_sight = _has_line_of_sight(target)
		lost_sight = 0.0 if has_sight else lost_sight + interval
		if lost_sight > 2.5:
			_drop_target()
	if state == State.ENGAGE and target != null:
		if global_position.distance_to(target.global_position) > 9.0 or not has_sight:
			_plan_path(target.global_position)
		else:
			path = PackedVector3Array()
	elif state == State.RETURN:
		if _inside_zone(global_position, 0.0):
			state = State.PATROL
			path = PackedVector3Array()
		elif path.is_empty():
			_plan_path(_zone_center())
	elif state == State.PATROL and path.is_empty() and patrol_wait <= 0.0:
		_plan_path(_patrol_point())


func _valid_target(player: KazanPlayer) -> bool:
	if not is_instance_valid(player) or not player.health.alive:
		return false
	if player.abilities != null and player.abilities.is_phased():
		return false
	return _inside_zone(player.global_position, settings.npc_leash_margin)


func _drop_target() -> void:
	target = null
	has_sight = false
	telegraph_left = 0.0
	_set_eye(false)
	state = State.PATROL if _inside_zone(global_position, 0.0) else State.RETURN
	path = PackedVector3Array()


func _acquire_target() -> KazanPlayer:
	var best: KazanPlayer = null
	var best_distance := settings.npc_aggro_range
	for player in combat.players.values():
		if not _valid_target(player):
			continue
		var distance := global_position.distance_to(player.global_position)
		if distance <= best_distance and _has_line_of_sight(player):
			best = player
			best_distance = distance
	return best


func _has_line_of_sight(player: KazanPlayer) -> bool:
	var from := eye_position()
	var to := player.global_position + Vector3.UP * (0.65 if player.crouched else 1.15)
	var query := PhysicsRayQueryParameters3D.create(from, to, 3, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.get("collider") == player


func _inside_zone(point: Vector3, margin: float) -> bool:
	if is_instance_valid(zone):
		return ZoneUtil.contains(zone, point, margin)
	return Vector2(point.x - home.x, point.z - home.z).length() <= 8.0 + margin


func _zone_center() -> Vector3:
	return ZoneUtil.center(zone) if is_instance_valid(zone) else home


func _patrol_point() -> Vector3:
	if is_instance_valid(zone):
		return ZoneUtil.random_point(zone, rng)
	var angle := rng.randf_range(0.0, TAU)
	return home + Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(1.0, 6.0)


func _plan_path(destination: Vector3) -> void:
	var map_rid := get_world_3d().navigation_map
	path = PackedVector3Array()
	if map_rid.is_valid() and NavigationServer3D.map_get_iteration_id(map_rid) > 0:
		path = NavigationServer3D.map_get_path(map_rid, global_position, destination, true)
	if path.size() < 2:
		# No baked navigation available: simple direct steering.
		path = PackedVector3Array([global_position, destination])
	path_index = 1


func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	patrol_wait = maxf(0.0, patrol_wait - delta)
	var desired := Vector3.ZERO
	if active:
		if telegraph_left > 0.0:
			telegraph_left -= delta
			_eye.scale = Vector3.ONE * (1.0 + 1.6 * (1.0 - telegraph_left / maxf(0.01, settings.npc_telegraph_time)))
			if telegraph_left <= 0.0:
				_fire()
		elif state == State.ENGAGE and target != null and has_sight and attack_cooldown <= 0.0 and _valid_target(target) and global_position.distance_to(target.global_position) <= settings.npc_attack_range:
			_begin_telegraph()
		if telegraph_left <= 0.0:
			desired = _follow_path()
	var facing := desired
	if target != null and (telegraph_left > 0.0 or has_sight):
		facing = target.global_position - global_position
	facing.y = 0.0
	if facing.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-facing.x, -facing.z), minf(1.0, delta * 10.0))
	velocity.x = desired.x * settings.npc_move_speed
	velocity.z = desired.z * settings.npc_move_speed
	velocity.y = -0.1 if is_on_floor() else velocity.y - 22.0 * delta
	move_and_slide()
	if global_position.y < -10.0:
		health.environmental_death()


func _follow_path() -> Vector3:
	while path_index < path.size():
		var point := path[path_index]
		var flat := Vector3(point.x - global_position.x, 0.0, point.z - global_position.z)
		if flat.length() > 0.6:
			return flat.normalized()
		path_index += 1
	if not path.is_empty():
		path = PackedVector3Array()
		if state == State.PATROL:
			patrol_wait = rng.randf_range(0.8, 2.2)
	return Vector3.ZERO


func _begin_telegraph() -> void:
	var aim_point := target.global_position + Vector3.UP * (0.65 if target.crouched else 1.15)
	locked_direction = (aim_point - eye_position()).normalized()
	telegraph_left = settings.npc_telegraph_time
	_set_eye(true)


func _fire() -> void:
	telegraph_left = 0.0
	_set_eye(false)
	attack_cooldown = settings.npc_attack_cooldown
	if locked_direction.is_zero_approx() or combat == null:
		return
	shots_fired += 1
	var from := eye_position()
	var to := from + locked_direction * settings.npc_attack_range
	var query := PhysicsRayQueryParameters3D.create(from, to, 3, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var point := to
	if not hit.is_empty():
		point = hit["position"]
		var collider: Object = hit.get("collider")
		if collider is KazanPlayer:
			var event := DamageEvent.new()
			event.source_id = target_id
			event.weapon_id = WEAPON_ID
			event.amount = settings.npc_damage
			event.hit_position = point
			combat.try_apply_npc_damage((collider as KazanPlayer).slot_id, event)
	ArsenalEffect.tracer(effects_parent, from, point, Color(1.0, 0.45, 0.2))
	ArsenalEffect.burst(effects_parent, point, Color(1.0, 0.45, 0.2), 0.12)


func _set_eye(charging: bool) -> void:
	if _eye_material == null:
		return
	_eye_material.albedo_color = Color(1.0, 0.25, 0.1) if charging else Color(0.3, 0.9, 1.0)
	_eye.scale = Vector3.ONE


func _on_health_died(_victim: int, source: int, weapon: StringName) -> void:
	active = false
	telegraph_left = 0.0
	velocity = Vector3.ZERO
	visible = false
	collision_layer = 0
	collision_mask = 0
	died.emit(target_id, source, weapon)
