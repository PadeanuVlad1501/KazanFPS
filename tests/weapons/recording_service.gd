class_name ArsenalRecordingService
extends BootstrapMockCombatService
## TEST ONLY: discriminate denied and accepted targets and record every attempt.

var denied_targets: Array[int] = []
var attempts: Array[int] = []


func try_apply_damage(target_id: int, hit: DamageEvent) -> bool:
	attempts.append(target_id)
	if denied_targets.has(target_id):
		return false
	return super.try_apply_damage(target_id, hit)
