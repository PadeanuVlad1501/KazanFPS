extends Node3D
## Standalone presentation range. Input polling is confined to this test scene,
## not the weapons. Mock service records events, never changes health or scores.

@onready var camera: Camera3D = $Camera3D
@onready var output: Label = $CanvasLayer/Readout
@onready var service: BootstrapMockCombatService = $MockCombatService
var ctx := ArsenalSandboxContext.new()
var weapons: Array[WeaponBase] = []
var selected: int = 0
var frame := InputFrame.new()
var primary_down: bool = false
var secondary_down: bool = false
var yaw: float = 0.0
var pitch: float = 0.0
var paused: bool = false


func _ready() -> void:
	ctx.combat = service
	ctx.projectile_parent = $WorldEffects
	camera.cull_mask = 1 | ctx.get_owner_view_layer_mask()
	_build_range()
	var catalog := WeaponCatalog.new()
	for slot in range(1, 5):
		var weapon := catalog.instantiate_weapon(slot)
		camera.add_child(weapon)
		weapons.append(weapon)
	weapons[0].equip(ctx)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _block(point: Vector3, size: Vector3, tint: Color, id: int = 0) -> void:
	var body := StaticBody3D.new()
	body.position = point
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	var mesh := BoxMesh.new()
	mesh.size = size
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = .9
	visual.material_override = mat
	body.add_child(visual)
	if id > 0:
		body.set_meta(&"target_id", id)
		ctx.targets.append(body)
	add_child(body)


func _build_range() -> void:
	_block(Vector3(0, -.2, -11), Vector3(18, .4, 30), Color(.22, .25, .26))
	_block(Vector3(0, 3, -23), Vector3(18, 6, .3), Color(.28, .31, .32))
	_block(Vector3(-8, 3, -11), Vector3(.3, 6, 25), Color(.25, .28, .30))
	_block(Vector3(8, 3, -11), Vector3(.3, 6, 25), Color(.25, .28, .30))
	_block(Vector3(0, 1.4, -2.6), Vector3(.65, 1.6, .36), Color(.8, .30, .13), 2)
	_block(Vector3(-2, 1.4, -4.4), Vector3(.75, 1.6, .4), Color(.27, .73, .66), 3)
	_block(Vector3(3.0, 1.4, -13), Vector3(1, 1.7, .4), Color(.91, .61, .19), 4)
	_block(Vector3(2.2, 1.0, -5.2), Vector3(1.0, 2.0, 1.3), Color(.43, .36, .29))
	for x in [-5.0, 5.0]:
		for z in [-5.0, -11.0, -17.0]:
			_block(Vector3(x, .015, z), Vector3(.15, .035, 3.0), Color(.81, .53, .15))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1, KEY_2, KEY_3, KEY_4:
				weapons[selected].unequip()
				selected = event.physical_keycode - KEY_1
				weapons[selected].equip(ctx)
				primary_down = false
				secondary_down = false
				frame = InputFrame.new()
			KEY_R: frame.reload_pressed = true
			KEY_Q:
				for weapon in weapons:
					weapon.reset_for_spawn()
				service.accepted_damage.clear()
				ctx.attack_reports = 0
				primary_down = false
				secondary_down = false
				frame = InputFrame.new()
			KEY_ESCAPE:
				paused = not paused
				weapons[selected].cancel_actions()
				primary_down = false
				secondary_down = false
				frame = InputFrame.new()
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if paused:
		return
	if event is InputEventMouseMotion:
		yaw -= event.relative.x * .0024
		pitch = clampf(pitch - event.relative.y * .0024, -1.35, 1.35)
		camera.rotation = Vector3(pitch, yaw, 0)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			frame.primary_pressed = frame.primary_pressed or (event.pressed and not primary_down)
			frame.primary_released = frame.primary_released or (not event.pressed and primary_down)
			primary_down = event.pressed
		if event.button_index == MOUSE_BUTTON_RIGHT:
			frame.secondary_pressed = frame.secondary_pressed or (event.pressed and not secondary_down)
			frame.secondary_released = frame.secondary_released or (not event.pressed and secondary_down)
			secondary_down = event.pressed


func _physics_process(delta: float) -> void:
	# Sandbox-only pause clears weapon actions and stops its independent effect/projectile ticks.
	$WorldEffects.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	ctx.active = not paused
	ctx.aim_origin = camera.global_position
	ctx.aim_direction = -camera.global_basis.z
	if not paused:
		var move := Vector3.ZERO
		move.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		move.z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		camera.position += Basis(Vector3.UP, yaw) * move.normalized() * 4.0 * delta
		camera.position.x = clampf(camera.position.x, -6.5, 6.5)
		camera.position.z = clampf(camera.position.z, -20.0, 1.5)
		ctx.aim_origin = camera.global_position
		frame.primary_held = primary_down
		frame.secondary_held = secondary_down
		weapons[selected].step_input(frame, delta)
		frame = InputFrame.new()
	camera.fov = ctx.requested_fov
	var hud := weapons[selected].get_hud_state()
	var mag := "—" if hud["ammo"] < 0 else "%d / %d" % [hud["ammo"], hud["capacity"]]
	var recent := "—"
	if not service.accepted_damage.is_empty():
		var hit := service.accepted_damage.back() as Dictionary
		recent = "%s → target %d: %.1f HP" % [hit["weapon_id"], hit["target_id"], hit["amount"]]
	# Keep mock history bounded during long demonstrations.
	if service.accepted_damage.size() > 200:
		service.accepted_damage = service.accepted_damage.slice(-100)
	output.text = "ARSENAL RANGE (MOCK DAMAGE)\n1 Reaper  ·  2 Last Stand  ·  3 Moonblade  ·  4 Chimera\nWASD / mouse  ·  LMB attack  ·  RMB ADS/charge  ·  R reload  ·  Q reset  ·  Esc pause\n\n%s  |  Ammo %s  |  %s\nCharge %d/3 (%d%%)  |  Attacks %d\nLast hit: %s" % [
		String(hud["weapon_id"]).capitalize(), mag, "PAUSED" if paused else hud["status_text"],
		hud["charge_stage"], int(hud["charge_fraction"] * 100), ctx.attack_reports, recent]
