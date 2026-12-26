class_name PlayerInputAdapter
extends RefCounted
## All input is routed by device. No global Input.is_action_pressed state.
var device: int = DeviceRegistry.UNBOUND
var settings: MovementSettings = MovementSettings.new()
var raw_primary: bool = false
var raw_secondary: bool = false
var block_primary: bool = false
var block_secondary: bool = false
var raw_sprint: bool = false
var left: Vector2 = Vector2.ZERO
var right: Vector2 = Vector2.ZERO
var mouse_delta: Vector2 = Vector2.ZERO
var keys: Dictionary = {}
var pending: InputFrame = InputFrame.new()
## Ballistic ability/shop edges; unused (and harmless) in FFA/TDM.
var extras_pending: AbilityInputFrame = AbilityInputFrame.new()

func _init(id: int = DeviceRegistry.UNBOUND, tuning: MovementSettings = null) -> void:
	if tuning != null:
		settings = tuning
	rebind(id)

func _primary(down: bool) -> void:
	if down == raw_primary:
		return
	raw_primary = down
	if not down:
		if not block_primary:
			pending.primary_released = true
		block_primary = false
	elif not block_primary:
		pending.primary_pressed = true

func _secondary(down: bool) -> void:
	if down == raw_secondary:
		return
	raw_secondary = down
	if not down:
		if not block_secondary:
			pending.secondary_released = true
		block_secondary = false
	elif not block_secondary:
		pending.secondary_pressed = true

func feed(event: InputEvent) -> void:
	if device == DeviceRegistry.UNBOUND:
		return
	if event is InputEventJoypadMotion and device >= 0 and event.device == device:
		var motion := event as InputEventJoypadMotion
		match motion.axis:
			JOY_AXIS_LEFT_X: left.x = motion.axis_value
			JOY_AXIS_LEFT_Y: left.y = -motion.axis_value
			JOY_AXIS_RIGHT_X: right.x = motion.axis_value
			JOY_AXIS_RIGHT_Y: right.y = motion.axis_value
			JOY_AXIS_TRIGGER_LEFT: _secondary(motion.axis_value >= (0.35 if raw_secondary else 0.55))
			JOY_AXIS_TRIGGER_RIGHT: _primary(motion.axis_value >= (0.35 if raw_primary else 0.55))
	elif event is InputEventJoypadButton and device >= 0 and event.device == device:
		var button := event as InputEventJoypadButton
		if button.button_index == JOY_BUTTON_LEFT_STICK:
			raw_sprint = button.pressed
		if not button.pressed:
			return
		match button.button_index:
			JOY_BUTTON_A: pending.jump_pressed = true
			JOY_BUTTON_X: pending.reload_pressed = true
			JOY_BUTTON_RIGHT_STICK: pending.crouch_pressed = true
			JOY_BUTTON_START: pending.pause_pressed = true
			JOY_BUTTON_DPAD_UP:
				pending.select_slot = 1
				extras_pending.shop_up = true
			JOY_BUTTON_DPAD_RIGHT: pending.select_slot = 2
			JOY_BUTTON_DPAD_DOWN:
				pending.select_slot = 3
				extras_pending.shop_down = true
			JOY_BUTTON_DPAD_LEFT: pending.select_slot = 4
			JOY_BUTTON_LEFT_SHOULDER: extras_pending.ability_1_pressed = true
			JOY_BUTTON_RIGHT_SHOULDER: extras_pending.ability_2_pressed = true
			JOY_BUTTON_Y: extras_pending.shop_buy = true
			JOY_BUTTON_B: extras_pending.shop_swap = true
	elif device == DeviceRegistry.KEYBOARD:
		if event is InputEventKey:
			var key := event as InputEventKey
			keys[key.physical_keycode] = key.pressed
			if not key.pressed or key.echo:
				return
			match key.physical_keycode:
				KEY_SPACE: pending.jump_pressed = true
				KEY_CTRL: pending.crouch_pressed = true
				KEY_R: pending.reload_pressed = true
				KEY_ESCAPE: pending.pause_pressed = true
				KEY_1: pending.select_slot = 1
				KEY_2: pending.select_slot = 2
				KEY_3: pending.select_slot = 3
				KEY_4: pending.select_slot = 4
				KEY_Q: extras_pending.ability_1_pressed = true
				KEY_E: extras_pending.ability_2_pressed = true
				KEY_UP: extras_pending.shop_up = true
				KEY_DOWN: extras_pending.shop_down = true
				KEY_F: extras_pending.shop_buy = true
				KEY_G: extras_pending.shop_swap = true
		elif event is InputEventMouseMotion:
			mouse_delta += (event as InputEventMouseMotion).relative
		elif event is InputEventMouseButton:
			var button := event as InputEventMouseButton
			if button.button_index == MOUSE_BUTTON_LEFT:
				_primary(button.pressed)
			elif button.button_index == MOUSE_BUTTON_RIGHT:
				_secondary(button.pressed)

func _deadzone(v: Vector2) -> Vector2:
	var length := minf(v.length(), 1.0)
	if length <= settings.deadzone:
		return Vector2.ZERO
	return v.normalized() * ((length - settings.deadzone) / maxf(0.01, 1.0 - settings.deadzone))

func sample(delta: float) -> InputFrame:
	var f := pending
	pending = InputFrame.new()
	if device == DeviceRegistry.KEYBOARD:
		f.move = Vector2(float(keys.get(KEY_D, false)) - float(keys.get(KEY_A, false)), float(keys.get(KEY_W, false)) - float(keys.get(KEY_S, false))).limit_length(1.0)
		# Normalize mouse delta into the same per-tick angular units used by player.
		f.look = Vector2(mouse_delta.x * settings.mouse_sensitivity / maxf(0.001, settings.yaw_rate * delta), mouse_delta.y * settings.mouse_sensitivity / maxf(0.001, settings.pitch_rate * delta))
		f.sprint_held = keys.get(KEY_SHIFT, false)
	elif device >= 0:
		f.move = _deadzone(left)
		f.look = _deadzone(right)
		f.sprint_held = raw_sprint
	f.primary_held = raw_primary and not block_primary
	f.secondary_held = raw_secondary and not block_secondary
	mouse_delta = Vector2.ZERO
	return f

func sample_extras() -> AbilityInputFrame:
	var extras := extras_pending
	extras_pending = AbilityInputFrame.new()
	return extras

func flush() -> void:
	# A held fire/charge must be released (without a release event) before reuse.
	block_primary = raw_primary
	block_secondary = raw_secondary
	pending = InputFrame.new()
	extras_pending = AbilityInputFrame.new()
	mouse_delta = Vector2.ZERO

func rebind(id: int) -> void:
	device = id
	raw_primary = false
	raw_secondary = false
	raw_sprint = false
	left = Vector2.ZERO
	right = Vector2.ZERO
	keys.clear()
	# A physical pad can be joined/rebound with a trigger already held.
	# Seed its raw state so no attack is synthesized until release/repress.
	if id >= 0 and Input.get_connected_joypads().has(id):
		raw_primary = Input.get_joy_axis(id, JOY_AXIS_TRIGGER_RIGHT) >= 0.55
		raw_secondary = Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT) >= 0.55
		left = Vector2(Input.get_joy_axis(id, JOY_AXIS_LEFT_X), -Input.get_joy_axis(id, JOY_AXIS_LEFT_Y))
		right = Vector2(Input.get_joy_axis(id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(id, JOY_AXIS_RIGHT_Y))
		raw_sprint = Input.is_joy_button_pressed(id, JOY_BUTTON_LEFT_STICK)
	elif id == DeviceRegistry.KEYBOARD:
		raw_primary = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		raw_secondary = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	flush()
