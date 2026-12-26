extends ArsenalWeapon

var charging: bool = false
var charge_time: float = 0.0


func cancel_actions() -> void:
	charging = false
	charge_time = 0.0
	super.cancel_actions()


func _charge_stage() -> int:
	if not charging:
		return 0
	if charge_time + 0.00001 >= tuning.stage_three:
		return 3
	if charge_time + 0.00001 >= tuning.stage_two:
		return 2
	if charge_time + 0.00001 >= tuning.stage_one:
		return 1
	return 0


func _charge_fraction() -> float:
	return clampf(charge_time / maxf(tuning.stage_three, 0.001), 0.0, 1.0)


func _update_weapon(frame: InputFrame, dt: float) -> void:
	if charging:
		if frame.secondary_released:
			var stage := _charge_stage()
			charging = false
			charge_time = 0.0
			_release(stage)
		elif secondary_latched:
			var before := _charge_stage()
			charge_time = minf(tuning.stage_three, charge_time + dt)
			if _charge_stage() > before:
				_play(&"charge_%d" % _charge_stage())
		else:
			# Lost input without a release edge is not a deliberate attack.
			charging = false
			charge_time = 0.0
		return
	if frame.secondary_pressed and _can_attack():
		charging = true
		charge_time = 0.0
		_play(&"charge_start")
		if frame.secondary_released:
			charging = false
			_release(0)
		return
	if frame.primary_pressed and _can_attack():
		_release(0)


func _release(stage: int) -> void:
	cooldown = tuning.recovery
	if stage == 3:
		context.report_attack()
		var parent := context.get_projectile_parent()
		var service := context.get_combat_service()
		if is_instance_valid(parent) and parent.is_inside_tree() and is_instance_valid(service):
			var bolt := MoonbladeProjectile.new()
			bolt.configure(context.get_owner_id(), context.get_aim_direction(),
				tuning.projectile_damage, tuning.projectile_speed, tuning.projectile_lifetime, service)
			parent.add_child(bolt)
			# Start at the authoritative aim origin so close walls cannot be bypassed.
			bolt.global_position = context.get_aim_origin()
		_play(&"energy")
	else:
		var amount := tuning.damage
		if stage == 1:
			amount = tuning.stage_one_damage
		elif stage == 2:
			amount = tuning.stage_two_damage
		_sweep(amount, false, ArsenalViewModel.charge_color(stage))
		_play(&"blade")
	model.fire(tuning.fire_animation, true, stage == 3)


func get_hud_state() -> Dictionary:
	var state := super.get_hud_state()
	if charging:
		state["can_attack"] = false
		state["status_text"] = "CHARGE %d / 3" % _charge_stage()
	return state
