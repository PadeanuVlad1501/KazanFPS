extends RefCounted
## Headless bootstrap regression suite. Returns a count and diagnostic failures.

var checks: int = 0
var failures: Array[String] = []


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func run(tree: SceneTree) -> Dictionary:
	checks = 0
	failures.clear()
	var a := InputFrame.new()
	var b := InputFrame.new()
	_check(a.move == Vector2.ZERO and a.look == Vector2.ZERO and a.select_slot == 0, "InputFrame starts neutral")
	a.primary_pressed = true
	a.move = Vector2.ONE
	_check(not b.primary_pressed and b.move == Vector2.ZERO, "InputFrame state is not shared")
	var base_ctx := WeaponContext.new()
	var base_service := CombatService.new()
	var event := DamageEvent.new()
	_check(not base_ctx.is_active() and not base_ctx.try_apply_damage(2, event), "Base context fails closed")
	_check(not base_service.try_apply_damage(2, event) and base_service.resolve_target_id(null) == 0, "Base service fails closed")
	base_service.free()

	var catalog := WeaponCatalog.new()
	var expected: Array[StringName] = [&"reaper", &"last_stand", &"moonblade", &"chimera"]
	for slot in range(1, 5):
		_check(catalog.get_weapon_id(slot) == expected[slot - 1], "Catalog slot %d identity" % slot)
		_check(catalog.get_scene_path(slot) == "res://weapons/implementations/%s.tscn" % expected[slot - 1], "Catalog slot %d path" % slot)
		var first := catalog.instantiate_weapon(slot)
		var second := catalog.instantiate_weapon(slot)
		_check(first != null and second != null, "Catalog slot %d creates instances" % slot)
		if first != null and second != null:
			_check(first != second and first.weapon_id == expected[slot - 1], "Catalog slot %d independent instances and ID" % slot)
			if not ResourceLoader.exists(catalog.get_scene_path(slot), "PackedScene"):
				_check(first is NullWeapon and not first.get_hud_state()["can_attack"], "Absent slot %d safely falls back" % slot)
		if first != null:
			first.free()
		if second != null:
			second.free()
	_check(catalog.instantiate_weapon(0) == null and catalog.instantiate_weapon(5) == null, "Out-of-range slot rejected")

	var host := Node3D.new()
	tree.root.add_child(host)
	var service := BootstrapMockCombatService.new()
	host.add_child(service)
	var ctx := BootstrapMockWeaponContext.new()
	ctx.projectile_parent = host
	ctx.combat = service
	ctx.owner_id = 1
	ctx.raycast_fixture = {"target_id": 2, "position": Vector3(0, 1.6, -4), "normal": Vector3.BACK, "collider": null}
	ctx.melee_fixture = [1, 2, 2, 3]
	var ctx2 := BootstrapMockWeaponContext.new()
	ctx2.owner_id = 2
	_check(ctx.get_owner_view_layer_mask() == 32 and ctx2.get_owner_view_layer_mask() == 64, "Per-owner viewmodel masks differ")
	_check(ctx.get_world() == host.get_world_3d() and ctx.get_projectile_parent() == host, "Mock shares its host world")
	_check(ctx.melee_targets(Vector3.ZERO, Vector3.FORWARD, 6.0, 50.0) == [2, 3], "Mock filters owner and duplicate melee fixture targets")
	var probe := BootstrapProbeWeapon.new()
	var other := BootstrapProbeWeapon.new()
	var view := Node3D.new()
	view.name = "ViewModel"
	var mesh := MeshInstance3D.new()
	view.add_child(mesh)
	probe.add_child(view)
	host.add_child(probe)
	host.add_child(other)
	_check(not probe.equipped and not probe.visible, "Weapons begin hidden and unequipped")
	probe.equip(ctx)
	_check(probe.equipped and probe.visible and mesh.layers == 32, "Equip shows weapon and isolates viewmodel")
	var mods := probe.get_modifiers()
	mods.bonus_health = 50
	_check(probe.get_modifiers().bonus_health == 0 and probe.get_modifiers().walk_speed_override == -1, "Modifier snapshots are fresh")
	var state := probe.get_hud_state()
	var expected_hud := ["weapon_id", "ammo", "capacity", "reloading", "ads", "charge_stage", "charge_fraction", "can_attack", "status_text"]
	_check(state.has_all(expected_hud) and state["ammo"] == 2, "HUD exposes required keys")
	var shot := InputFrame.new()
	shot.primary_pressed = true
	probe.step_input(shot, 1.0 / 60.0)
	_check(probe.ammo == 1 and other.ammo == 2, "Ammo runtime state is per instance")
	_check(ctx.attack_reports == 1 and service.accepted_damage.size() == 1, "One press reports one attack and requests one damage event")
	if service.accepted_damage.size() == 1:
		_check(service.accepted_damage[0]["source_id"] == 1 and service.accepted_damage[0]["target_id"] == 2, "Damage event preserves attribution")
	else:
		_check(false, "Missing damage attribution event")
	var held := InputFrame.new()
	held.primary_held = true
	probe.step_input(held, 1.0 / 60.0)
	_check(probe.ammo == 1 and ctx.attack_reports == 1, "Probe is edge-triggered")
	var ads_frame := InputFrame.new()
	ads_frame.secondary_pressed = true
	probe.step_input(ads_frame, 1.0 / 60.0)
	_check(ctx.ads_enabled and probe.ads, "ADS request reaches owner context")
	probe.unequip()
	_check(not probe.equipped and not probe.visible and not ctx.ads_enabled and probe.context == null, "Unequip clears context, visibility, ADS")
	probe.equip(ctx)
	_check(probe.ammo == 1, "Re-equip preserves magazine")
	ctx.active = false
	probe.step_input(shot, 1.0 / 60.0)
	_check(probe.ammo == 1 and ctx.attack_reports == 1, "Inactive owner cannot attack")
	probe.reset_for_spawn()
	_check(probe.ammo == 2 and not probe.ads, "Spawn resets probe magazine and transient actions")
	event.source_id = 1
	event.weapon_id = &"contract_probe"
	event.amount = 7.0
	_check(not ctx.try_apply_damage(2, event), "Inactive per-player context denies new attacks")
	_check(ctx.get_combat_service().try_apply_damage(2, event), "Delayed projectile seam can use match service after source inactive")
	_check(not service.try_apply_damage(1, event), "Mock service rejects self hit")
	probe.unequip()
	host.free()
	return {"checks": checks, "failures": failures.duplicate()}
