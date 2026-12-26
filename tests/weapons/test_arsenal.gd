extends RefCounted

var checks: int = 0
var failures: Array[String] = []
var host: Node3D
var ctx: ArsenalRecordingContext
var service: BootstrapMockCombatService


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func _fixture(tree: SceneTree) -> void:
	host = Node3D.new()
	tree.root.add_child(host)
	service = BootstrapMockCombatService.new()
	host.add_child(service)
	ctx = ArsenalRecordingContext.new()
	ctx.combat = service
	ctx.projectile_parent = host
	ctx.melee_fixture = [1, 2, 2, 3]
	ctx.raycast_fixture = {"target_id": 2, "position": Vector3(0, 1.6, -2)}


func _weapon(slot: int) -> ArsenalWeapon:
	var weapon := WeaponCatalog.new().instantiate_weapon(slot) as ArsenalWeapon
	host.add_child(weapon)
	weapon.equip(ctx)
	weapon.rng.seed = 1234
	return weapon


func _press(weapon: ArsenalWeapon, dt: float = 0.0, aim: bool = false) -> void:
	var frame := InputFrame.new()
	frame.primary_pressed = true
	frame.primary_held = true
	frame.secondary_pressed = aim
	frame.secondary_held = aim
	weapon.step_input(frame, dt)


func _hold(weapon: ArsenalWeapon, dt: float, aim: bool = false) -> void:
	var frame := InputFrame.new()
	frame.primary_held = true
	frame.secondary_held = aim
	weapon.step_input(frame, dt)


func _wait(weapon: ArsenalWeapon, dt: float) -> void:
	weapon.step_input(InputFrame.new(), dt)


func _reload(weapon: ArsenalWeapon) -> void:
	var frame := InputFrame.new()
	frame.reload_pressed = true
	weapon.step_input(frame, 0.0)


func _charge(weapon: ArsenalWeapon, seconds: float) -> void:
	var begin := InputFrame.new()
	begin.secondary_pressed = true
	begin.secondary_held = true
	weapon.step_input(begin, 0.0)
	var hold := InputFrame.new()
	hold.secondary_held = true
	weapon.step_input(hold, seconds)


func _release(weapon: ArsenalWeapon) -> void:
	var frame := InputFrame.new()
	frame.secondary_released = true
	weapon.step_input(frame, 0.0)


func _amounts(expected: float, count: int, label: String) -> void:
	_check(service.accepted_damage.size() == count, label + ": event count")
	for hit in service.accepted_damage:
		_check(is_equal_approx(hit["amount"], expected), label + ": damage")
		_check(hit["source_id"] == 1, label + ": source")


func _projectiles() -> Array[MoonbladeProjectile]:
	var result: Array[MoonbladeProjectile] = []
	for child in host.get_children():
		if child is MoonbladeProjectile:
			result.append(child)
	return result


func _reaper(tree: SceneTree) -> void:
	_fixture(tree)
	var weapon := _weapon(1)
	var mods := weapon.get_modifiers()
	_check(mods.bonus_health == 50 and mods.walk_speed_override == 14 and mods.sprint_speed_override == 22 and mods.crouch_speed_override == 5.5, "Reaper modifiers match balance")
	mods.bonus_health = 0
	_check(weapon.get_modifiers().bonus_health == 50, "Modifier snapshot independent")
	_press(weapon)
	_amounts(30, 2, "Reaper unique sweep")
	_check(ctx.attack_reports == 1 and ctx.sweeps.size() == 1, "Reaper reports one attack")
	_check(ctx.sweeps[0]["range"] == 6 and ctx.sweeps[0]["half_angle"] == 50, "Reaper range and cone passed to authoritative query")
	for hit in service.accepted_damage:
		_check(hit["poison_duration"] == 3 and hit["poison_dps"] == 2 and hit["weapon_id"] == &"reaper", "Reaper poison request and attribution")
	_press(weapon, .699)
	_check(ctx.attack_reports == 1, "No cooldown bypass")
	_press(weapon, .001)
	_check(ctx.attack_reports == 2, "Reaper fires at 0.7 seconds")
	weapon.cancel_actions()
	_press(weapon, .1)
	_check(ctx.attack_reports == 2, "Cancel doesn't clear recovery")
	_wait(weapon, .7)
	ctx.melee_fixture.clear()
	_press(weapon)
	_check(ctx.attack_reports == 3 and service.accepted_damage.size() == 4, "Miss still reports; occluded/absent target no event")
	_wait(weapon, .7)
	ctx.melee_fixture = [2]
	service.accept_damage = false
	_press(weapon)
	_check(service.accepted_damage.size() == 4, "Rejected hit cannot apply poison")
	weapon.unequip()
	_press(weapon, 1)
	_check(ctx.attack_reports == 4, "Unequipped Reaper inert")
	host.free()


func _last_stand(tree: SceneTree) -> void:
	_fixture(tree)
	var weapon := _weapon(2)
	_check(weapon.ammo == 5 and weapon.get_hud_state()["capacity"] == 5, "Last Stand starts full")
	var other := _weapon(2)
	var max_hip := 0.0
	for shot in range(5):
		service.accepted_damage.clear()
		ctx.rays.clear()
		_press(weapon, .55 if shot else 0)
		_amounts(13 if shot == 4 else 9, 5, "Last Stand shot %d" % (shot + 1))
		_check(ctx.rays.size() == 5, "Five rays per shot")
		for ray in ctx.rays:
			var angle := rad_to_deg(ctx.aim_direction.angle_to(ray["direction"]))
			max_hip = maxf(max_hip, angle)
			_check(angle <= 8.001 and ray["distance"] == 35 and ray["origin"] == ctx.aim_origin, "Hip spread and distance")
		_check(weapon.ammo == 4 - shot, "Cylinder consumes one round")
		_check(other.ammo == 5, "Independent cylinder")
	_hold(weapon, .55)
	_press(weapon)
	_check(ctx.attack_reports == 5 and weapon.ammo == 0, "Empty cannot attack")
	_reload(weapon)
	_press(weapon, 1.49)
	_check(weapon.ammo == 0 and weapon.get_hud_state()["reloading"], "No attack during reload")
	_wait(weapon, .01)
	_check(weapon.ammo == 5, "Reload fills after 1.5 s")
	ctx.rays.clear()
	service.accepted_damage.clear()
	_press(weapon, 0, true)
	_check(ctx.ads_enabled and ctx.requested_fov == 55, "Last Stand ADS")
	_amounts(9, 5, "Reload resets boosted sequence")
	for ray in ctx.rays:
		_check(rad_to_deg(ctx.aim_direction.angle_to(ray["direction"])) <= 4.001, "ADS tightened cone")
	_check(max_hip > 4.0, "Seeded hip spread is wider than ADS")
	_hold(weapon, .55, true)
	_check(weapon.ammo == 4, "Semi-auto held does not fire")
	_reload(weapon)
	_wait(weapon, .2)
	weapon.unequip()
	_check(not ctx.ads_enabled and not weapon.get_hud_state()["reloading"], "Unequip cancels reload and ADS")
	weapon.equip(ctx)
	_wait(weapon, 2)
	_check(weapon.ammo == 4, "Canceled partial reload doesn't refill on return")
	_reload(weapon)
	_wait(weapon, 1.5)
	service.accepted_damage.clear()
	_press(weapon)
	_amounts(9, 5, "Partial reload starts normal shot sequence")
	_wait(weapon, .55)
	ctx.raycast_fixture = {"target_id": 0, "position": Vector3(0, 1.6, -1)}
	service.accepted_damage.clear()
	_press(weapon)
	_check(service.accepted_damage.is_empty(), "Geometry blocks pellets")
	weapon.reset_for_spawn()
	_check(weapon.ammo == 5 and not weapon.ads, "Spawn resets cylinder")
	host.free()


func _moonblade(tree: SceneTree) -> void:
	_fixture(tree)
	var weapon := _weapon(3)
	_press(weapon)
	_amounts(35, 2, "Moonblade normal swipe")
	for pair in [[.449, 0, 35], [.45, 1, 40], [.949, 1, 40], [.95, 2, 45], [1.599, 2, 45]]:
		_wait(weapon, .65)
		service.accepted_damage.clear()
		_charge(weapon, pair[0])
		_check(weapon.get_hud_state()["charge_stage"] == pair[1], "Charge stage boundary %s" % pair[0])
		_check(not weapon.get_hud_state()["can_attack"] and service.accepted_damage.is_empty(), "Charging does not attack")
		# Primary during charge is ignored.
		var input := InputFrame.new()
		input.primary_pressed = true
		input.secondary_held = true
		weapon.step_input(input, 0)
		_check(service.accepted_damage.is_empty(), "Primary blocked while charging")
		_release(weapon)
		_amounts(pair[2], 2, "Charge release %s" % pair[0])
	_wait(weapon, .65)
	_charge(weapon, 1.6)
	_check(weapon.get_hud_state()["charge_stage"] == 3 and weapon.get_hud_state()["charge_fraction"] == 1.0, "Stage 3 threshold")
	_hold(weapon, 2.0, true)
	_check(_projectiles().is_empty(), "No auto-projectile at cap")
	var prior := ctx.attack_reports
	_release(weapon)
	_check(_projectiles().size() == 1 and ctx.attack_reports == prior + 1, "Exactly one bolt on release")
	_release(weapon)
	_check(_projectiles().size() == 1, "Repeated release doesn't duplicate bolt")
	if _projectiles().size() == 1:
		var bolt := _projectiles()[0]
		_check(bolt.source_id == 1 and bolt.damage == 60 and bolt.speed == 28 and bolt.remaining == 2, "Projectile launch snapshots tuning")
		ctx.active = false
		service.accepted_damage.clear()
		bolt._impact(2, Vector3(0, 1, -3))
		bolt._impact(2, Vector3(0, 1, -3))
		_amounts(60, 1, "Delayed hit after source death, once")
		ctx.active = true
	_wait(weapon, .65)
	_charge(weapon, 1.2)
	weapon.cancel_actions()
	prior = ctx.attack_reports
	_release(weapon)
	_check(ctx.attack_reports == prior and weapon.get_hud_state()["charge_stage"] == 0, "Cancel never attacks")
	_charge(weapon, 1.2)
	weapon.unequip()
	weapon.equip(ctx)
	_release(weapon)
	_check(ctx.attack_reports == prior, "Swap cancels charge")
	_charge(weapon, .5)
	ctx.active = false
	_release(weapon)
	_check(ctx.attack_reports == prior and weapon.get_hud_state()["charge_fraction"] == 0.0, "Inactive context cancels charge")
	host.free()


func _chimera(tree: SceneTree) -> void:
	_fixture(tree)
	var weapon := _weapon(4)
	_check(weapon.ammo == 40, "Chimera starts 40")
	_press(weapon)
	_hold(weapon, .09)
	_check(weapon.ammo == 39, "Auto waits for interval")
	_hold(weapon, .01)
	_amounts(9, 2, "Hip fire auto cadence")
	_check(weapon.ammo == 38, "Both hip shots cost one")
	_check(ctx.rays[0]["distance"] == 60 and rad_to_deg(ctx.aim_direction.angle_to(ctx.rays[0]["direction"])) <= 3.001, "Hip cone")
	weapon.cancel_actions()
	_hold(weapon, .1)
	_check(weapon.ammo == 38, "Held auto after cancel requires fresh press")
	service.accepted_damage.clear()
	ctx.rays.clear()
	for i in range(3):
		_press(weapon, .8 if i else 0, true)
		_check(weapon.ammo == 28 - 10 * i, "Sniper shares magazine and costs 10")
	_amounts(50, 3, "Sniper flat damage")
	_check(ctx.ads_enabled and ctx.requested_fov == 35, "Chimera ADS FOV")
	for ray in ctx.rays:
		_check(ray["direction"].is_equal_approx(ctx.aim_direction) and ray["distance"] == 100, "Sniper aim and max range")
	_hold(weapon, .8, true)
	_press(weapon, 0, true)
	_check(weapon.ammo == 8 and service.accepted_damage.size() == 3, "Insufficient rounds block sniper")
	_check(not weapon.get_hud_state()["can_attack"] and "Reload" in weapon.get_hud_state()["status_text"], "Insufficient sniper ammo HUD")
	_press(weapon)
	_check(weapon.ammo == 7 and not ctx.ads_enabled, "Hip can spend remainder")
	_reload(weapon)
	_wait(weapon, 1.69)
	_check(weapon.ammo == 7, "Chimera reload not early")
	_wait(weapon, .01)
	_check(weapon.ammo == 40 and not weapon.get_hud_state()["reloading"], "Chimera reload complete")
	_press(weapon, .1, true)
	_check(weapon.ammo == 30, "Sniper after reload")
	weapon.unequip()
	weapon.equip(ctx)
	_check(weapon.ammo == 30 and not ctx.ads_enabled, "Chimera swap preserves ammo")
	weapon.reset_for_spawn()
	_check(weapon.ammo == 40, "Spawn restores Chimera")
	var tap := InputFrame.new()
	tap.primary_pressed = true
	tap.primary_released = true
	weapon.step_input(tap, .016)
	_check(weapon.ammo == 39, "Short tap containing both edges still fires once")
	_hold(weapon, .1)
	_check(weapon.ammo == 39, "Released short tap does not latch auto fire")
	host.free()


func _presentation(tree: SceneTree) -> void:
	_fixture(tree)
	for slot in range(1, 5):
		var weapon := _weapon(slot)
		var other := WeaponCatalog.new().instantiate_weapon(slot) as ArsenalWeapon
		host.add_child(other)
		var ctx2 := ArsenalRecordingContext.new()
		ctx2.owner_id = 2
		other.equip(ctx2)
		var flash := weapon.model.flash
		_check(flash.layers == 32 and other.model.flash.layers == 64, "Owner-only model layers slot %d" % slot)
		_check(weapon.model.charge.material_override != other.model.charge.material_override, "Independent charge material slot %d" % slot)
		_check(weapon.model.rig.get_child_count() >= 7, "Authored silhouette slot %d" % slot)
		_check(weapon.get_hud_state().has_all(["weapon_id", "ammo", "capacity", "ads", "reloading", "charge_stage", "charge_fraction", "can_attack", "status_text"]), "HUD keys slot %d" % slot)
		weapon.unequip()
		_check(not weapon.visible and not flash.visible, "Hide and reset pose on unequip")
	for cue in ArsenalAudio.CLIPS:
		var clip: AudioStream = ArsenalAudio.CLIPS[cue]
		_check(clip.get_length() > 0 and clip.get_length() < 1, "Bounded SFX " + String(cue))
	for i in range(ArsenalEffect.LIMIT + 10):
		ArsenalEffect.burst(host, Vector3.ZERO, Color.WHITE, .1)
	_check(tree.get_nodes_in_group(ArsenalEffect.GROUP).size() == ArsenalEffect.LIMIT, "World effects capped")
	host.free()


func run(tree: SceneTree) -> Dictionary:
	_reaper(tree)
	_last_stand(tree)
	_moonblade(tree)
	_chimera(tree)
	_presentation(tree)
	return {"checks": checks, "failures": failures}
