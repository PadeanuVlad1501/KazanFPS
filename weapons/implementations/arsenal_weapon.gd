class_name ArsenalWeapon
extends WeaponBase
## Shared runtime and presentation seam. Only step_input advances weapon timers.
## The player supplies the aim/queries and owns all combat and lifecycle policy.

@export var tuning: ArsenalTuning
@onready var model: ArsenalViewModel = get_node("ViewModel")
@onready var sound: AudioStreamPlayer3D = get_node("Sound")
@onready var feedback_sound: AudioStreamPlayer3D = get_node("FeedbackSound")
var ammo: int = -1
var cooldown: float = 0.0
var reload_remaining: float = 0.0
var ads: bool = false
var primary_latched: bool = false
var secondary_latched: bool = false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	super._ready()
	ammo = tuning.capacity


func equip(ctx: WeaponContext) -> void:
	super.equip(ctx)
	primary_latched = false
	secondary_latched = false


func cancel_actions() -> void:
	super.cancel_actions()
	reload_remaining = 0.0
	ads = false
	primary_latched = false
	secondary_latched = false
	if is_instance_valid(model):
		model.clear_pose()
	if is_instance_valid(sound):
		sound.stop()
	if is_instance_valid(feedback_sound):
		feedback_sound.stop()


func reset_for_spawn() -> void:
	super.reset_for_spawn()
	ammo = tuning.capacity
	cooldown = 0.0


func step_input(frame: InputFrame, delta: float) -> void:
	if not equipped or context == null:
		return
	if not context.is_active():
		cancel_actions()
		return
	var dt := maxf(delta, 0.0)
	cooldown = maxf(0.0, cooldown - dt)
	if cooldown < 0.00001:
		cooldown = 0.0
	primary_latched = _latch(primary_latched, frame.primary_pressed, frame.primary_held, frame.primary_released)
	secondary_latched = _latch(secondary_latched, frame.secondary_pressed, frame.secondary_held, frame.secondary_released)
	if reload_remaining > 0.0:
		reload_remaining = maxf(0.0, reload_remaining - dt)
		if reload_remaining < 0.00001:
			reload_remaining = 0.0
			ammo = tuning.capacity
			_play(&"reload_finish")
	_update_weapon(frame, dt)
	model.advance(dt, ads, reload_remaining / maxf(tuning.reload_time, 0.001), _charge_stage(), _charge_fraction())


func _latch(previous: bool, pressed: bool, held: bool, released: bool) -> bool:
	return not released and (pressed or (held and previous))


func _update_weapon(_frame: InputFrame, _dt: float) -> void:
	pass


func _charge_stage() -> int:
	return 0


func _charge_fraction() -> float:
	return 0.0


func _can_attack(cost: int = 0) -> bool:
	return equipped and context != null and context.is_active() and cooldown <= 0.0 and reload_remaining <= 0.0 and (cost == 0 or ammo >= cost)


func _start_reload() -> bool:
	if ammo < 0 or ammo >= tuning.capacity or reload_remaining > 0.0:
		return false
	reload_remaining = tuning.reload_time
	_set_ads(false)
	_play(&"reload")
	return true


## Optional duck-typed hook used by the Ballistic kill-reload passive (proposed,
## not part of the frozen WeaponBase contract). Shortens only a reload already
## in progress; returns false (no effect) otherwise.
func scale_active_reload(factor: float) -> bool:
	if reload_remaining <= 0.0 or not is_finite(factor) or factor <= 0.0 or factor >= 1.0:
		return false
	reload_remaining *= factor
	return true


func _set_ads(enable: bool) -> void:
	if ads == enable:
		return
	ads = enable
	context.request_ads(ads, tuning.ads_fov if ads else 75.0)


func _event(amount: float, point: Vector3) -> DamageEvent:
	var hit := DamageEvent.new()
	hit.source_id = context.get_owner_id()
	hit.weapon_id = weapon_id
	hit.amount = amount
	hit.hit_position = point
	return hit


func _sweep(amount: float, poison: bool, tint: Color) -> void:
	var origin := context.get_aim_origin()
	var forward := context.get_aim_direction()
	context.report_attack()
	var seen: Array[int] = []
	for target in context.melee_targets(origin, forward, tuning.range_m, tuning.sweep_angle * 0.5):
		if target <= 0 or target == context.get_owner_id() or seen.has(target):
			continue
		seen.append(target)
		# Contract returns IDs only, not contact positions. Approximate the world cue at the sweep midpoint.
		var point := origin + forward * minf(tuning.range_m * 0.5, 2.0)
		var hit := _event(amount, point)
		if poison:
			hit.poison_duration = tuning.poison_duration
			hit.poison_dps = tuning.poison_dps
		if context.try_apply_damage(target, hit):
			ArsenalEffect.burst(context.get_projectile_parent(), point, tint, 0.3)
			_play(&"poison" if poison else &"impact")
	ArsenalEffect.sweep(context.get_projectile_parent(), origin, forward, tuning.range_m, tuning.sweep_angle, tint)


## Uniform solid-angle sample from a cone around aim; independent per ray and instance.
func _spread_direction(forward: Vector3, degrees: float) -> Vector3:
	var axis := forward.normalized()
	if degrees <= 0.0:
		return axis
	var right := axis.cross(Vector3.UP)
	if right.length_squared() < 0.001:
		right = axis.cross(Vector3.RIGHT)
	right = right.normalized()
	var up := right.cross(axis).normalized()
	var cosine := rng.randf_range(cos(deg_to_rad(degrees)), 1.0)
	var sine := sqrt(maxf(0.0, 1.0 - cosine * cosine))
	var phi := rng.randf_range(0.0, TAU)
	return (axis * cosine + (right * cos(phi) + up * sin(phi)) * sine).normalized()


func _hitscan(amount: float, distance: float, spread: float, tint: Color, tracer: bool = true) -> void:
	var origin := context.get_aim_origin()
	var direction := _spread_direction(context.get_aim_direction(), spread)
	var result := context.raycast(origin, direction, distance)
	var point: Vector3 = result.get("position", origin + direction * distance)
	if not result.is_empty():
		var target := int(result.get("target_id", 0))
		if target > 0 and target != context.get_owner_id():
			if context.try_apply_damage(target, _event(amount, point)):
				ArsenalEffect.burst(context.get_projectile_parent(), point, tint, 0.12)
		else:
			ArsenalEffect.burst(context.get_projectile_parent(), point, Color(1.0, 0.65, 0.35), 0.10)
	if tracer:
		# World cue starts on the actual ray (not a displaced cosmetic muzzle).
		ArsenalEffect.tracer(context.get_projectile_parent(), origin, point, tint)


func _play(cue: StringName) -> void:
	if is_instance_valid(sound):
		ArsenalAudio.play(feedback_sound if cue in [&"poison", &"impact"] else sound, cue)


func get_hud_state() -> Dictionary:
	var state := super.get_hud_state()
	state["ammo"] = ammo
	state["capacity"] = tuning.capacity
	state["ads"] = ads
	state["reloading"] = reload_remaining > 0.0
	state["can_attack"] = _can_attack(1 if tuning.capacity > 0 else 0)
	state["charge_stage"] = _charge_stage()
	state["charge_fraction"] = _charge_fraction()
	if reload_remaining > 0.0:
		state["status_text"] = "Reloading"
	elif ammo == 0:
		state["status_text"] = "Reload"
	return state
