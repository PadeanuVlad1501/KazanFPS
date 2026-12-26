class_name BootstrapMockWeaponContext
extends WeaponContext
## Deterministic test fixtures; not a replacement for production physics queries.

var owner_id: int = 1
var active: bool = true
var aim_origin: Vector3 = Vector3(0, 1.6, 0)
var aim_direction: Vector3 = Vector3.FORWARD
var projectile_parent: Node3D = null
var combat: CombatService = null
var raycast_fixture: Dictionary = {}
var melee_fixture: Array[int] = []
var attack_reports: int = 0
var ads_enabled: bool = false
var requested_fov: float = 75.0


func get_owner_id() -> int:
	return owner_id


func get_aim_origin() -> Vector3:
	return aim_origin


func get_aim_direction() -> Vector3:
	return aim_direction.normalized()


func get_muzzle_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, aim_origin + get_aim_direction() * 0.2)


func get_world() -> World3D:
	if is_instance_valid(projectile_parent) and projectile_parent.is_inside_tree():
		return projectile_parent.get_world_3d()
	return null


func get_projectile_parent() -> Node3D:
	return projectile_parent if is_instance_valid(projectile_parent) else null


func raycast(_origin: Vector3, _direction: Vector3, distance: float) -> Dictionary:
	if not active or distance <= 0.0:
		return {}
	return raycast_fixture.duplicate()


func melee_targets(_origin: Vector3, _forward: Vector3, range_m: float, _half_angle_deg: float) -> Array[int]:
	var result: Array[int] = []
	if active and range_m > 0.0:
		for target in melee_fixture:
			if target > 0 and target != owner_id and not result.has(target):
				result.append(target)
	return result


func try_apply_damage(target_id: int, hit: DamageEvent) -> bool:
	if not is_active() or not is_instance_valid(combat) or hit == null or hit.source_id != owner_id:
		return false
	return combat.try_apply_damage(target_id, hit)


func request_ads(enabled: bool, vertical_fov: float) -> void:
	ads_enabled = enabled and active
	requested_fov = vertical_fov if ads_enabled else 75.0


func report_attack() -> void:
	if active:
		attack_reports += 1


func get_owner_view_layer_mask() -> int:
	if owner_id < 1 or owner_id > 4:
		return 0
	# Layer 1: world; 2–5: bodies; 6–9: first-person viewmodels.
	return 1 << (4 + owner_id)


func is_active() -> bool:
	return active


func get_combat_service() -> CombatService:
	return combat if is_instance_valid(combat) else null
