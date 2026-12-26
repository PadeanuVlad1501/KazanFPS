class_name CombatService
extends Node
## Match-lifetime damage service seam. Real rules live in core/match/.
## Base deliberately rejects damage; a mock or production implementation overrides it.

func try_apply_damage(_target_id: int, _hit: DamageEvent) -> bool:
	return false


func resolve_target_id(_collider: Object) -> int:
	return 0
