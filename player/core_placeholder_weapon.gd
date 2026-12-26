class_name CorePlaceholderWeapon
extends WeaponBase
## Development-only generic test gun. Never use as an arsenal implementation.
var ammo: int = 8
var recovery: float = 0.0
var ads: bool = false

func _ready() -> void:
	var view := Node3D.new()
	view.name = "ViewModel"
	add_child(view)
	var shape := BoxMesh.new()
	shape.size = Vector3(0.18, 0.16, 0.46)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.26, 0.31, 0.33)
	shape.material = material
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.position = Vector3(0.23, -0.22, -0.5)
	view.add_child(mesh)
	super._ready()

func step_input(frame: InputFrame, delta: float) -> void:
	if not equipped or context == null or not context.is_active():
		return
	recovery = maxf(0.0, recovery - delta)
	if frame.secondary_pressed:
		ads = true
		context.request_ads(true, 55.0)
	if frame.secondary_released:
		cancel_actions()
	if frame.reload_pressed:
		ammo = 8
	if frame.primary_pressed and recovery <= 0.0 and ammo > 0:
		ammo -= 1
		recovery = 0.35
		context.report_attack()
		var hit := context.raycast(context.get_aim_origin(), context.get_aim_direction(), 60.0)
		var target := int(hit.get("target_id", 0))
		if target > 0:
			var damage := DamageEvent.new()
			damage.source_id = context.get_owner_id()
			damage.weapon_id = weapon_id
			damage.amount = 25.0
			damage.hit_position = hit.get("position", Vector3.ZERO)
			context.try_apply_damage(target, damage)

func cancel_actions() -> void:
	ads = false
	super.cancel_actions()

func reset_for_spawn() -> void:
	ammo = 8
	recovery = 0.0
	super.reset_for_spawn()

func get_modifiers() -> WeaponModifiers:
	var mods := WeaponModifiers.new()
	# Demonstrate the modifier pipeline before the real Reaper is merged.
	if weapon_id == &"reaper":
		mods.bonus_health = 50.0
		mods.walk_speed_override = 14.0
		mods.sprint_speed_override = 22.0
		mods.crouch_speed_override = 5.5
	return mods

func get_hud_state() -> Dictionary:
	var state := super.get_hud_state()
	state["ammo"] = ammo
	state["capacity"] = 8
	state["ads"] = ads
	state["can_attack"] = equipped and recovery <= 0.0 and ammo > 0
	state["status_text"] = "DEV PLACEHOLDER — generic test shot"
	return state
