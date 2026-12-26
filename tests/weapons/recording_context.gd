class_name ArsenalRecordingContext
extends BootstrapMockWeaponContext
## Records contract queries; fixtures stay deterministic.

var rays: Array[Dictionary] = []
var sweeps: Array[Dictionary] = []


func raycast(origin: Vector3, direction: Vector3, distance: float) -> Dictionary:
	rays.append({"origin": origin, "direction": direction, "distance": distance})
	return super.raycast(origin, direction, distance)


func melee_targets(origin: Vector3, forward: Vector3, range_m: float, half_angle_deg: float) -> Array[int]:
	sweeps.append({"origin": origin, "direction": forward, "range": range_m, "half_angle": half_angle_deg})
	return super.melee_targets(origin, forward, range_m, half_angle_deg)
