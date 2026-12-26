class_name BootstrapProbeWeapon
extends WeaponBase
## A deliberately tiny test-only weapon exercising the shared contract.
## NOT a production slot. Delete/replace only after the bootstrap tests are migrated.

const CAPACITY: int = 2
var ammo: int = CAPACITY
var ads: bool = false


func _init() -> void:
	weapon_id = &"contract_probe"


func step_input(frame: InputFrame, _delta: float) -> void:
	if not equipped or context == null or not context.is_active():
		return
	if frame.secondary_pressed:
		ads = true
		context.request_ads(true, 50.0)
	if frame.secondary_released:
		cancel_actions()
	if frame.reload_pressed:
		ammo = CAPACITY
	if frame.primary_pressed and ammo > 0:
		ammo -= 1
		context.report_attack()
		var hit := context.raycast(context.get_aim_origin(), context.get_aim_direction(), 10.0)
		var target_id := int(hit.get("target_id", 0))
		if target_id > 0:
			var event := DamageEvent.new()
			event.source_id = context.get_owner_id()
			event.weapon_id = weapon_id
			event.amount = 7.0
			event.hit_position = hit.get("position", Vector3.ZERO)
			context.try_apply_damage(target_id, event)


func cancel_actions() -> void:
	ads = false
	super.cancel_actions()


func reset_for_spawn() -> void:
	ammo = CAPACITY
	super.reset_for_spawn()


func get_hud_state() -> Dictionary:
	var state := super.get_hud_state()
	state["ammo"] = ammo
	state["capacity"] = CAPACITY
	state["ads"] = ads
	state["can_attack"] = equipped and context != null and context.is_active() and ammo > 0
	state["status_text"] = "Test probe only"
	return state
