extends Node3D
## Standalone preview & solo walkabout playtest for Ballistic District.
## Run via Godot F6 or: godot --path . res://tests/maps/ballistic_preview.tscn
## Keys 1-6: landmark overview cameras | Tab: toggle playable KazanPlayer walkabout | R: test canal fall recovery.

@onready var camera: Camera3D = $PreviewCamera
@onready var label: Label = $CanvasLayer/Panel/Label
@onready var arena: BallisticDistrictArena = $BallisticDistrict

const VIEWS: Array[Dictionary] = [
	{"name": "Overview (90x74m)", "eye": Vector3(-52, 44, 48), "target": Vector3(0, 0, 0), "fov": 62.0},
	{"name": "Central Neutral NPC Courtyard", "eye": Vector3(-13, 5.5, -11), "target": Vector3(2, 1.8, 2), "fov": 76.0},
	{"name": "North Shop Promenade & Wallrun Canal", "eye": Vector3(-22, 4.5, -31), "target": Vector3(8, 2.0, -33), "fov": 76.0},
	{"name": "South Market Alley & Rooftop Bridge", "eye": Vector3(-25, 5.2, 23), "target": Vector3(12, 3.0, 20), "fov": 76.0},
	{"name": "Team 1 Alpha Cobalt Buy Zone", "eye": Vector3(-34, 4.5, -12), "target": Vector3(-40, 2.5, 4), "fov": 74.0},
	{"name": "Team 2 Omega Coral Buy Zone", "eye": Vector3(34, 4.5, 12), "target": Vector3(40, 2.5, -4), "fov": 74.0},
]

var _view_index: int = 0
var _walk_mode: bool = false
var _player: KazanPlayer


func _ready() -> void:
	_show_view(0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_TAB:
			_toggle_walk_mode()
			return
		if _walk_mode and k == KEY_ESCAPE:
			_toggle_walk_mode()
			return
		if _walk_mode and k == KEY_B and is_instance_valid(_player):
			_player.global_position = Vector3(0.0, -1.0, -32.0)
			_player.velocity = Vector3(0.0, -5.0, 0.0)
			return
		if not _walk_mode and k >= KEY_1 and k <= KEY_6:
			_show_view(k - KEY_1)
			return
	if _walk_mode and is_instance_valid(_player):
		_player.input.feed(event)


func _process(_delta: float) -> void:
	if _walk_mode and is_instance_valid(_player):
		camera.global_transform = _player.aim.global_transform
		camera.fov = _player.ads_fov


func _toggle_walk_mode() -> void:
	_walk_mode = not _walk_mode
	if _walk_mode:
		if not is_instance_valid(_player):
			_player = KazanPlayer.new()
			_player.slot_id = 1
			_player.settings = preload("res://player/movement_defaults.tres").duplicate() as MovementSettings
			_player.input = PlayerInputAdapter.new(DeviceRegistry.KEYBOARD, _player.settings)
			add_child(_player)
			var ctx := WeaponContext.new()
			_player.initialize(ctx, 2, true, 0.0)
			_player.visual.visible = false
		_player.global_transform = arena.spawn_points[1]
		_player.velocity = Vector3.ZERO
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		label.text = "BALLISTIC DISTRICT / WALKABOUT (WASD + Mouse, Shift/Space/Ctrl, B test canal fall recovery, Tab/Esc exit)"
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_show_view(_view_index)


func _show_view(index: int) -> void:
	_view_index = index
	var view := VIEWS[index]
	camera.global_position = view["eye"]
	camera.look_at(view["target"], Vector3.UP)
	camera.fov = view["fov"]
	label.text = "BALLISTIC DISTRICT / %s\n1 Overview · 2 Courtyard · 3 North Wallrun · 4 South Alley · 5 T1 Base · 6 T2 Base · Tab Walkabout" % view["name"]
