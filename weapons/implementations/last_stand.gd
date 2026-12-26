extends ArsenalWeapon


func _update_weapon(frame: InputFrame, _dt: float) -> void:
	if frame.reload_pressed and _start_reload():
		return
	_set_ads(secondary_latched and reload_remaining <= 0.0)
	if not frame.primary_pressed or not _can_attack(1):
		return
	var boosted := ammo == 1
	ammo -= 1
	cooldown = tuning.recovery
	context.report_attack()
	var tint := Color(1.0, 0.38, 0.08) if boosted else Color(1.0, 0.78, 0.32)
	var amount := tuning.boosted_damage if boosted else tuning.damage
	var spread := tuning.ads_spread if ads else tuning.spread
	for i in range(tuning.pellets):
		_hitscan(amount, tuning.range_m, spread, tint)
	model.fire(tuning.fire_animation, false, boosted)
	_play(&"boosted" if boosted else &"revolver")


func get_hud_state() -> Dictionary:
	var state := super.get_hud_state()
	if ammo == 1 and reload_remaining <= 0.0:
		state["status_text"] = "FIFTH SHOT"
	return state
