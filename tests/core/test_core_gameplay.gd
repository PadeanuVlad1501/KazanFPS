extends RefCounted
var checks: int = 0
var failures: Array[String] = []

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures.append(detail)

func joy_axis(id: int, axis: int, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.device = id
	event.axis = axis as JoyAxis
	event.axis_value = value
	return event

func event_damage(amount: float, source: int = 2) -> DamageEvent:
	var hit := DamageEvent.new()
	hit.source_id = source
	hit.weapon_id = &"test"
	hit.amount = amount
	return hit

func run(tree: SceneTree) -> Dictionary:
	checks = 0
	failures.clear()
	var registry := DeviceRegistry.new()
	check(registry.join(10) == 1 and registry.join(11) == 2, "Two distinct devices occupy separate slots")
	check(registry.join(10) == 0, "Duplicate join rejected")
	check(registry.join(DeviceRegistry.KEYBOARD) == 3 and registry.join(12) == 4 and registry.join(13) == 0, "Four slots maximum")
	check(registry.disconnect_device(11) == 2 and not registry.all_connected() and registry.slots.size() == 4, "Disconnect reserves slot")
	check(not registry.rebind(2, 10) and registry.rebind(2, 13) and registry.slot_for(13) == 2, "Explicit unused-device rebind")
	var a := PlayerInputAdapter.new(10)
	var b := PlayerInputAdapter.new(13)
	var joy := joy_axis(10, JOY_AXIS_LEFT_Y, -1.0)
	a.feed(joy)
	b.feed(joy)
	check(a.sample(0.016).move.y > 0.9 and b.sample(0.016).move == Vector2.ZERO, "Controller motion is device isolated")
	a.feed(joy_axis(10, JOY_AXIS_RIGHT_X, 0.1))
	check(a.sample(0.016).look == Vector2.ZERO, "Stick deadzone")
	var trigger := joy_axis(10, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	a.feed(trigger)
	b.feed(trigger)
	var f := a.sample(0.016)
	check(f.primary_pressed and f.primary_held and not b.sample(0.016).primary_pressed, "Trigger press and held states isolated")
	check(not a.sample(0.016).primary_pressed, "Held trigger doesn't repeat press edge")
	a.flush()
	check(not a.sample(0.016).primary_held, "Flush blocks still-held trigger")
	a.feed(joy_axis(10, JOY_AXIS_TRIGGER_RIGHT, 0.0))
	check(not a.sample(0.016).primary_released, "Blocked trigger release suppressed")
	a.feed(trigger)
	check(a.sample(0.016).primary_pressed, "Fresh trigger press after release accepted")
	var kb := PlayerInputAdapter.new(DeviceRegistry.KEYBOARD)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	kb.feed(key)
	a.feed(key)
	check(kb.sample(0.016).move.y == 1.0 and b.sample(0.016).move == Vector2.ZERO, "Keyboard dedicated to one slot")

	var hp := HealthComponent.new()
	var base := WeaponModifiers.new()
	var reaper := WeaponModifiers.new()
	reaper.bonus_health = 50
	hp.reset_for_spawn(reaper, 1.0)
	check(hp.base_hp == 100.0 and hp.bonus_hp == 50.0, "Respawn sets separate pools")
	check(not hp.receive(event_damage(30)), "Spawn protection rejects direct damage")
	hp.end_protection()
	check(hp.receive(event_damage(30)) and hp.bonus_hp == 20.0 and hp.base_hp == 100.0, "Bonus health consumed first")
	check(hp.receive(event_damage(40)) and hp.bonus_hp == 0.0 and hp.base_hp == 80.0, "Overflow consumes base health")
	hp.replace_modifiers(base)
	check(hp.base_hp == 80.0 and hp.bonus_capacity == 0.0, "Unequipping bonus never restores base HP")
	hp.tick(4.0)
	check(hp.base_hp == 80.0, "Regeneration waits 5 seconds")
	hp.tick(2.0)
	check(is_equal_approx(hp.base_hp, 95.0), "Regen only heals elapsed time after delay")
	var poison := event_damage(5.0)
	poison.poison_duration = 3.0
	poison.poison_dps = 2.0
	hp.receive(poison)
	hp.tick(1.0)
	check(is_equal_approx(hp.base_hp, 88.0) and hp.poison_remaining == 2.0 and hp.damage_age == 0.0, "Poison ticks and delays regen")
	poison.source_id = 3
	hp.receive(poison)
	check(hp.poison_remaining == 3.0 and hp.poison_dps == 2.0 and hp.poison_source == 3, "Poison refresh and latest attacker, not stacking")
	hp.tick(1.0)
	check(is_equal_approx(hp.base_hp, 81.0), "Refreshed poison ticks once")
	var deaths: Array[int] = []
	hp.died.connect(func(_v: int, source: int, _w: StringName): deaths.append(source))
	hp.receive(event_damage(100.0, 3))
	check(not hp.alive and deaths == [3] and hp.poison_remaining == 0.0, "Death emits once and clears poison")
	check(not hp.receive(event_damage(100.0)) and deaths.size() == 1, "Dead player cannot take another scoring hit")
	hp.reset_for_spawn(base, 0)
	check(hp.alive and hp.base_hp == 100.0 and hp.bonus_hp == 0, "Respawn health reset")
	hp.environmental_death()
	check(not hp.alive and deaths == [3, 0], "Environmental death attribution is zero")
	hp.reset_for_spawn(base, 0)
	var lethal_poison := event_damage(99, 2)
	lethal_poison.poison_duration = 3.0
	lethal_poison.poison_dps = 2.0
	hp.receive(lethal_poison)
	hp.tick(1.0)
	check(not hp.alive and deaths == [3, 0, 2], "Poison can score a single attributed kill")
	hp.free()

	var rules := MatchRules.new()
	var config := MatchSettings.new()
	config.kill_limit = 5
	var ids: Array[int] = [1, 2]
	var teams: Dictionary[int, int] = {1: 1, 2: 2}
	check(rules.start(ids, teams, config), "Two-player FFA valid")
	check(not rules.record_kill(1, 1) and not rules.record_kill(2, 0), "Suicides and environment don't score")
	for _i in range(5):
		rules.record_kill(2, 1)
	check(not rules.active and rules.winner_id == 1 and rules.scores[1] == 5, "FFA configurable win threshold")
	check(not rules.record_kill(2, 1) and rules.scores[1] == 5, "Post-match kills denied")
	config.mode = MatchSettings.Mode.TDM
	var ids3: Array[int] = [1, 2, 3]
	var ids4: Array[int] = [1, 2, 3, 4]
	var teams4: Dictionary[int, int] = {1: 1, 2: 2, 3: 1, 4: 2}
	check(not rules.start(ids3, teams4, config) and rules.start(ids4, teams4, config), "Balanced TDM only")
	check(not rules.record_kill(3, 1) and rules.record_kill(2, 1) and rules.team_scores[1] == 1, "TDM score ignores team kill")
	config.mode = MatchSettings.Mode.FFA
	config.time_limit = 1.0
	rules.start(ids, teams, config)
	rules.tick(1.0)
	check(rules.sudden_death and rules.active, "Time tie activates sudden death")
	rules.record_kill(1, 2)
	check(rules.winner_id == 2 and not rules.active, "Sudden death next eligible kill wins")

	var host := Node3D.new()
	tree.root.add_child(host)
	var inv := WeaponInventory.new()
	host.add_child(inv)
	var ctx := BootstrapMockWeaponContext.new()
	inv.initialize(ctx, 1, true)
	check(inv.active_slot == 1 and inv.get_modifiers().bonus_health == 50.0, "Selected Reaper provides modifier snapshot")
	check(inv.try_switch(2) and inv.switch_remaining == 60.0, "First successful swap starts global 60s lock")
	check(not inv.try_switch(3) and not inv.try_switch(2) and inv.switch_remaining == 60.0, "Locked and same-slot attempts do not change lock")
	check(inv.get_modifiers().bonus_health == 0.0, "Switch removes Reaper modifiers")
	inv.tick(10.0)
	inv.on_death()
	inv.reset_for_spawn()
	check(inv.active_slot == 2 and inv.switch_remaining == 50.0 and inv.get_active().equipped, "Death preserves selection and lock while respawn re-equips")
	inv.tick(50.0)
	check(inv.try_switch(4), "Swap allowed exactly after cooldown")
	host.free()
	return {"checks": checks, "failures": failures.duplicate()}
