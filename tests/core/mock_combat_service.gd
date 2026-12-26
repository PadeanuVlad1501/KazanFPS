class_name BootstrapMockCombatService
extends CombatService
## Test fixture only. No real health, teams, scoring, or world validation.

var accept_damage: bool = true
var accepted_damage: Array[Dictionary] = []


func try_apply_damage(target_id: int, hit: DamageEvent) -> bool:
	if not accept_damage or hit == null or target_id <= 0 or hit.source_id <= 0 or target_id == hit.source_id or hit.amount <= 0.0:
		return false
	accepted_damage.append({
		"target_id": target_id,
		"source_id": hit.source_id,
		"weapon_id": hit.weapon_id,
		"amount": hit.amount,
		"hit_position": hit.hit_position,
		"poison_duration": hit.poison_duration,
		"poison_dps": hit.poison_dps,
	})
	return true


func resolve_target_id(collider: Object) -> int:
	if is_instance_valid(collider) and collider.has_meta(&"target_id"):
		return int(collider.get_meta(&"target_id"))
	return 0
