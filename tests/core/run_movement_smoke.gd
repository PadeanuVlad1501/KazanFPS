extends SceneTree
## Dedicated arena-independent physics movement regression.
## godot --headless --path . --script res://tests/core/run_movement_smoke.gd

var checks := 0
var failures := 0
var host: Node3D
var player: KazanPlayer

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

func _block(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	host.add_child(body)
	return body

func _axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 10
	event.axis = axis
	event.axis_value = value
	player.input.feed(event)

func _button(button: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 10
	event.button_index = button
	event.pressed = down
	player.input.feed(event)

func _tap(button: JoyButton) -> void:
	_button(button, true)
	_button(button, false)

func _speed() -> float:
	return Vector2(player.velocity.x, player.velocity.z).length()

func _run() -> void:
	host = Node3D.new()
	root.add_child(host)
	_block(Vector3(0, -0.5, 0), Vector3(300, 1, 300))
	var mock := BootstrapMockCombatService.new()
	host.add_child(mock)
	var ctx := BootstrapMockWeaponContext.new()
	ctx.combat = mock
	ctx.projectile_parent = host
	player = KazanPlayer.new()
	player.settings = (load("res://player/movement_defaults.tres") as MovementSettings).duplicate() as MovementSettings
	player.input = PlayerInputAdapter.new(10, player.settings)
	player.position = Vector3(0, 0.08, 0)
	host.add_child(player)
	player.initialize(ctx, 2, false, 0.0)
	await _frames(8)
	_check(player.is_on_floor(), "Player settles onto real floor")

	_axis(JOY_AXIS_LEFT_Y, -1.0)
	await _frames(8)
	_check(absf(_speed() - player.settings.walk_speed) < 0.1, "Walk reaches cap within eight physics ticks")
	_axis(JOY_AXIS_LEFT_X, 1.0)
	await _frames(12)
	_check(absf(_speed() - player.settings.walk_speed) < 0.1, "Diagonal speed does not exceed walk cap")
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _frames(6)
	_check(_speed() < 0.1, "Ground braking stops normal walk quickly")

	_axis(JOY_AXIS_LEFT_Y, -1.0)
	_button(JOY_BUTTON_LEFT_STICK, true)
	await _frames(13)
	_check(absf(_speed() - player.settings.sprint_speed) < 0.1, "Sprint reaches tuned cap promptly")
	_tap(JOY_BUTTON_RIGHT_STICK)
	await _frames(2)
	_check(player.crouched and player.slide_left > 0.0 and player.slide_lock > 0.0, "Sprint plus crouch starts slide with cooldown")
	_check(_speed() > player.settings.sprint_speed and _speed() <= player.settings.sprint_speed * 1.15 + 0.1, "Slide briefly boosts sprint speed within cap")
	_tap(JOY_BUTTON_A)
	await _frames(3)
	_check(not player.crouched and player.slide_left == 0.0 and player.velocity.y > 0.0, "Jump cancels slide and restores standing capsule")
	_check(player.slide_lock > 0.0, "Jump cancel cannot reset slide cooldown")
	# Let a jump land, but not enough time for the 1.2s slide lock to expire.
	await _frames(42)
	_check(player.is_on_floor() and player.slide_lock > 0.0, "Landing happens while reuse is locked")
	_tap(JOY_BUTTON_RIGHT_STICK)
	await _frames(2)
	_check(player.crouched and player.slide_left == 0.0, "Crouch while locked cannot start a second slide")

	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_button(JOY_BUTTON_LEFT_STICK, false)
	await _frames(8)
	# Low ceiling just above crouched capsule, well below standing head.
	var ceiling := _block(player.global_position + Vector3(0, 1.45, 0), Vector3(5, 0.3, 5))
	await _frames(3)
	_tap(JOY_BUTTON_RIGHT_STICK)
	await _frames(2)
	_check(player.crouched and is_equal_approx(player.capsule.height, KazanPlayer.CROUCH_HEIGHT), "Low ceiling blocks standing")
	ceiling.queue_free()
	await _frames(4)
	_tap(JOY_BUTTON_RIGHT_STICK)
	await _frames(3)
	_check(not player.crouched and is_equal_approx(player.capsule.height, KazanPlayer.STAND_HEIGHT), "Stand works once ceiling is removed")

	_check(player.inventory.try_switch(1), "Select actual Reaper")
	_check(player.mods.sprint_speed_override == 22.0 and player.health.bonus_hp == 50.0, "Reaper retains existing movement and HP modifiers")
	_axis(JOY_AXIS_LEFT_Y, -1.0)
	_button(JOY_BUTTON_LEFT_STICK, true)
	await _frames(15)
	_check(absf(_speed() - 22.0) < 0.1, "Reaper reaches existing 22 m/s sprint cap without changing weapon balance")
	_tap(JOY_BUTTON_RIGHT_STICK)
	await _frames(3)
	_check(player.slide_left > 0 and _speed() > 22.0 and _speed() <= 22.0 * 1.15 + 0.1, "Reaper slide scales with equipped sprint cap")
	# Put a ceiling over the sliding player and check jump cannot enlarge capsule into geometry.
	var low_roof := _block(player.global_position + Vector3(0, 1.45, -2), Vector3(5, 0.3, 12))
	await _frames(2)
	_tap(JOY_BUTTON_A)
	await _frames(3)
	_check(player.crouched and player.slide_left > 0.0 and player.velocity.y <= 0.1, "Slide jump cannot expand inside low geometry")
	low_roof.queue_free()
	_axis(JOY_AXIS_LEFT_Y, 0.0)
	_button(JOY_BUTTON_LEFT_STICK, false)
	await _frames(50)
	_check(player.slide_left == 0.0 and player.crouched and _speed() < 0.1, "Slide ends and brakes without infinite motion")
	host.queue_free()
	await process_frame
	print("MOVEMENT SMOKE: checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
