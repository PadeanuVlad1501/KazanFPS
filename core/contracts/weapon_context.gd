class_name WeaponContext
extends RefCounted
## Per-owner bridge into shared gameplay. Weapons must not access player internals.
## The base is deliberately inert; core implements it, tests can supply a mock.

func get_owner_id() -> int:
	return 0


func get_aim_origin() -> Vector3:
	return Vector3.ZERO


func get_aim_direction() -> Vector3:
	return Vector3.FORWARD


func get_muzzle_transform() -> Transform3D:
	return Transform3D.IDENTITY


func get_world() -> World3D:
	return null


func get_projectile_parent() -> Node3D:
	return null


func raycast(_origin: Vector3, _direction: Vector3, _distance: float) -> Dictionary:
	return {}


func melee_targets(_origin: Vector3, _forward: Vector3, _range_m: float, _half_angle_deg: float) -> Array[int]:
	return []


func try_apply_damage(_target_id: int, _hit: DamageEvent) -> bool:
	return false


func request_ads(_enabled: bool, _vertical_fov: float) -> void:
	pass


func report_attack() -> void:
	pass


func get_owner_view_layer_mask() -> int:
	return 0


func is_active() -> bool:
	return false


func get_combat_service() -> CombatService:
	return null
