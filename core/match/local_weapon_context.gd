class_name LocalWeaponContext
extends WeaponContext
## Per-owner bridge. Delayed projectiles retain the separate match service.
var owner: KazanPlayer
var combat: LocalCombatService
var projectile_parent: Node3D

func get_owner_id() -> int:
	return owner.slot_id if is_instance_valid(owner) else 0

func get_aim_origin() -> Vector3:
	return owner.aim.global_position if is_instance_valid(owner) and is_instance_valid(owner.aim) else Vector3.ZERO

func get_aim_direction() -> Vector3:
	return -owner.aim.global_basis.z.normalized() if is_instance_valid(owner) and is_instance_valid(owner.aim) else Vector3.FORWARD

func get_muzzle_transform() -> Transform3D:
	# Gameplay muzzle begins at the eye; visual model may have its own offset.
	return owner.aim.global_transform if is_instance_valid(owner) and is_instance_valid(owner.aim) else Transform3D.IDENTITY

func get_world() -> World3D:
	return owner.get_world_3d() if is_instance_valid(owner) and owner.is_inside_tree() else null

func get_projectile_parent() -> Node3D:
	return projectile_parent if is_instance_valid(projectile_parent) else null

func raycast(origin: Vector3, direction: Vector3, distance: float) -> Dictionary:
	return combat.ray_from(owner, origin, direction, distance) if is_active() else {}

func melee_targets(origin: Vector3, forward: Vector3, range_m: float, half_angle_deg: float) -> Array[int]:
	if is_active():
		return combat.melee_query(owner, origin, forward, range_m, half_angle_deg)
	return []

func try_apply_damage(target_id: int, hit: DamageEvent) -> bool:
	return is_active() and hit != null and hit.source_id == get_owner_id() and combat.try_apply_damage(target_id, hit)

func request_ads(enabled: bool, vertical_fov: float) -> void:
	if is_instance_valid(owner):
		owner.ads_fov = clampf(vertical_fov, 20.0, 100.0) if enabled and is_active() else 75.0

func report_attack() -> void:
	if is_active():
		owner.health.end_protection()

func get_owner_view_layer_mask() -> int:
	return 1 << (4 + get_owner_id()) if get_owner_id() > 0 else 0

func is_active() -> bool:
	return is_instance_valid(owner) and is_instance_valid(combat) and owner.health != null and owner.health.alive and combat.accepting_damage and combat.rules != null and combat.rules.active

func get_combat_service() -> CombatService:
	return combat if is_instance_valid(combat) else null
