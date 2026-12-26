extends ArsenalWeapon


func _update_weapon(frame: InputFrame, _dt: float) -> void:
	if frame.reload_pressed and _start_reload():
		return
	_set_ads(secondary_latched and reload_remaining <= 0.0)
	var cost := tuning.sniper_cost if ads else 1
	var triggered := frame.primary_pressed if ads else (frame.primary_pressed or primary_latched)
	if not triggered or not _can_attack(cost):
		return
	ammo -= cost
	cooldown = tuning.sniper_recovery if ads else tuning.recovery
	context.report_attack()
	var tint := Color(0.22, 0.85, 1.0) if ads else Color(1.0, 0.70, 0.25)
	_hitscan(tuning.sniper_damage if ads else tuning.damage,
		tuning.sniper_range if ads else tuning.range_m, 0.0 if ads else tuning.spread, tint)
	model.fire(0.30 if ads else tuning.fire_animation, false, ads)
	_play(&"sniper" if ads else &"rifle")


func get_hud_state() -> Dictionary:
	var state := super.get_hud_state()
	state["can_attack"] = _can_attack(tuning.sniper_cost if ads else 1)
	if ads and ammo < tuning.sniper_cost and reload_remaining <= 0.0:
		state["status_text"] = "Reload: sniper needs %d" % tuning.sniper_cost
	return state
