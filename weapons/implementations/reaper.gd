extends ArsenalWeapon


func get_modifiers() -> WeaponModifiers:
	var result := super.get_modifiers()
	result.bonus_health = tuning.bonus_health
	result.walk_speed_override = tuning.walk_speed
	result.sprint_speed_override = tuning.sprint_speed
	result.crouch_speed_override = tuning.crouch_speed
	return result


func _update_weapon(frame: InputFrame, _dt: float) -> void:
	if frame.primary_pressed and _can_attack():
		cooldown = tuning.recovery
		_sweep(tuning.damage, true, Color(0.35, 1.0, 0.18))
		model.fire(tuning.fire_animation, true)
		_play(&"reaper")
