class_name ZoneUtil
extends RefCounted
## Geometric containment for authored Area3D zones (buy zones, neutral zone).
## Pure shape math: no physics monitoring, works the same tick a zone is added.
## Supports Box/Sphere/Cylinder/Capsule CollisionShape3D children.


static func shapes(area: Area3D) -> Array[CollisionShape3D]:
	var result: Array[CollisionShape3D] = []
	if not is_instance_valid(area):
		return result
	for child in area.get_children():
		if child is CollisionShape3D:
			result.append(child)
		for nested in child.get_children():
			if nested is CollisionShape3D:
				result.append(nested)
	return result


## ignore_y: test the footprint only (default), so jumping inside a short zone still counts.
static func contains(area: Area3D, point: Vector3, margin: float = 0.0, ignore_y: bool = true) -> bool:
	if not is_instance_valid(area) or not area.is_inside_tree():
		return false
	for shape_node in shapes(area):
		if shape_node.disabled or shape_node.shape == null:
			continue
		var local := shape_node.global_transform.affine_inverse() * point
		var shape := shape_node.shape
		if shape is BoxShape3D:
			var half := (shape as BoxShape3D).size * 0.5 + Vector3.ONE * margin
			if absf(local.x) <= half.x and absf(local.z) <= half.z and (ignore_y or absf(local.y) <= half.y):
				return true
		elif shape is SphereShape3D:
			var radius := (shape as SphereShape3D).radius + margin
			var flat := Vector3(local.x, 0.0 if ignore_y else local.y, local.z)
			if flat.length() <= radius:
				return true
		elif shape is CylinderShape3D:
			var cylinder := shape as CylinderShape3D
			if Vector2(local.x, local.z).length() <= cylinder.radius + margin and (ignore_y or absf(local.y) <= cylinder.height * 0.5 + margin):
				return true
		elif shape is CapsuleShape3D:
			var capsule := shape as CapsuleShape3D
			if Vector2(local.x, local.z).length() <= capsule.radius + margin and (ignore_y or absf(local.y) <= capsule.height * 0.5 + margin):
				return true
	return false


static func contains_any(areas: Array, point: Vector3, margin: float = 0.0) -> bool:
	for area in areas:
		if area is Area3D and contains(area, point, margin):
			return true
	return false


static func center(area: Area3D) -> Vector3:
	var list := shapes(area)
	if not list.is_empty():
		return list[0].global_position
	return area.global_position if is_instance_valid(area) else Vector3.ZERO


static func random_point(area: Area3D, rng: RandomNumberGenerator) -> Vector3:
	var list := shapes(area)
	if list.is_empty():
		return center(area)
	var shape_node := list[rng.randi_range(0, list.size() - 1)]
	var local := Vector3.ZERO
	var shape := shape_node.shape
	if shape is BoxShape3D:
		var half := (shape as BoxShape3D).size * 0.5
		local = Vector3(rng.randf_range(-half.x, half.x) * 0.85, 0.0, rng.randf_range(-half.z, half.z) * 0.85)
	else:
		var radius := 1.0
		if shape is SphereShape3D:
			radius = (shape as SphereShape3D).radius
		elif shape is CylinderShape3D:
			radius = (shape as CylinderShape3D).radius
		elif shape is CapsuleShape3D:
			radius = (shape as CapsuleShape3D).radius
		var angle := rng.randf_range(0.0, TAU)
		var distance := sqrt(rng.randf()) * radius * 0.85
		local = Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
	return shape_node.global_transform * local
