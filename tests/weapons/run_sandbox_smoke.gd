extends SceneTree
## Exercise the actual range HUD after a real hit, the previously missed path.
## godot --headless --path . --script res://tests/weapons/run_sandbox_smoke.gd

var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)

func _frames(num: int) -> void:
	for i in range(num):
		await physics_frame
		await process_frame

func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	return event

func _run() -> void:
	var range_scene := (load("res://tests/weapons/arsenal_sandbox.tscn") as PackedScene).instantiate()
	root.add_child(range_scene)
	await _frames(3)
	var readout := range_scene.get_node("CanvasLayer/Readout") as Label
	var service := range_scene.get_node("MockCombatService") as BootstrapMockCombatService
	_check(readout.text.contains("Last hit: —"), "Empty range shows no recent hit")
	var attack := InputEventMouseButton.new()
	attack.button_index = MOUSE_BUTTON_LEFT
	attack.pressed = true
	range_scene._unhandled_input(attack)
	await _frames(4)
	_check(not service.accepted_damage.is_empty(), "Real Reaper swipe records damage on range target")
	_check(readout.text.contains("Last hit: reaper → target ") and readout.text.contains("30.0 HP"), "HUD formats actual integer-valued damage")
	attack.pressed = false
	range_scene._unhandled_input(attack)
	var hit := DamageEvent.new()
	hit.source_id = 1
	hit.weapon_id = &"chimera"
	hit.amount = 9.5
	_check(service.try_apply_damage(2, hit), "Mock accepts fractional damage")
	await _frames(3)
	_check(readout.text.contains("Last hit: chimera → target 2: 9.5 HP"), "HUD formats fractional damage")
	range_scene._unhandled_input(_key(KEY_ESCAPE))
	await _frames(4)
	_check(readout.text.contains("PAUSED") and readout.text.contains("9.5 HP"), "Last hit remains readable while paused")
	range_scene._unhandled_input(_key(KEY_Q))
	await _frames(2)
	_check(readout.text.contains("Last hit: —"), "Reset clears damage readout")
	range_scene.queue_free()
	await process_frame
	print("SANDBOX SMOKE: checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
