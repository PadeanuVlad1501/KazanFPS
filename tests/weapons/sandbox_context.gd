class_name ArsenalSandboxContext
extends BootstrapMockWeaponContext
## TEST ONLY: real physics geometry + mock damage sink for standalone range.
## Production core must supply its own query/team/health rules.

var targets: Array[Node3D] = []
var shooter_rids: Array[RID] = []


func raycast(origin: Vector3, direction: Vector3, distance: float) -> Dictionary:
	if not active or get_world() == null:
		return {}
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction.normalized() * distance, 0xffffffff, shooter_rids)
	query.collide_with_areas = true
	query.hit_from_inside = true
	var result := get_world().direct_space_state.intersect_ray(query)
	if not result.is_empty():
		result["target_id"] = combat.resolve_target_id(result["collider"])
	return result


func melee_targets(origin: Vector3, forward: Vector3, range_m: float, half_angle_deg: float) -> Array[int]:
	var result: Array[int] = []
	for target in targets:
		if not is_instance_valid(target):
			continue
		var id := combat.resolve_target_id(target)
		var offset := target.global_position - origin
		if id <= 0 or id == owner_id or result.has(id) or offset.length() > range_m or offset.is_zero_approx():
			continue
		if forward.angle_to(offset.normalized()) > deg_to_rad(half_angle_deg):
			continue
		var hit := raycast(origin, offset.normalized(), offset.length() + .01)
		if int(hit.get("target_id", 0)) == id:
			result.append(id)
	return result
