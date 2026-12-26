extends Node3D
## Standalone preview & solo walkabout playtest for Freight District.
## Run via Godot F6 or: godot --path . res://tests/maps/freight_preview.tscn
## Keys 1-5: landmark overview cameras | Tab: toggle playable KazanPlayer walkabout (WASD/Mouse/Shift/Space/Ctrl).

@onready var camera: Camera3D = $PreviewCamera
@onready var label: Label = $CanvasLayer/Panel/Label
@onready var arena: FreightDistrictArena = $FreightDistrict

const VIEWS: Array[Dictionary] = [
	{"name": "Overview (100x84m)", "eye": Vector3(-56, 46, 52), "target": Vector3(0, 0, 0), "fov": 62.0},
	{"name": "North Rail Yard & Boxcars", "eye": Vector3(-34, 6.5, -27), "target": Vector3(6, 2.5, -28), "fov": 75.0},
	{"name": "Central Freight Street", "eye": Vector3(-32, 3.2, 2.0), "target": Vector3(12, 2.2, 0.0), "fov": 75.0},
	{"name": "South Warehouses & Skybridge", "eye": Vector3(-20, 6.0, 20.5), "target": Vector3(14, 3.6, 20.5), "fov": 75.0},
	{"name": "West Grain Silos (Team 1)", "eye": Vector3(-24, 5.0, -10), "target": Vector3(-40, 6.0, -22), "fov": 72.0},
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
		if not _walk_mode and k >= KEY_1 and k <= KEY_5:
			_show_view(k - KEY_1)
			return
		if _walk_mode and k == KEY_ESCAPE:
			_toggle_walk_mode()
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
		_player.global_transform = arena.spawn_points[2]
		_player.velocity = Vector3.ZERO
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		label.text = "FREIGHT DISTRICT / WALKABOUT (WASD + Mouse, Shift sprint, Space jump, Ctrl crouch/slide, Tab/Esc exit)"
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_show_view(_view_index)


func _show_view(index: int) -> void:
	_view_index = index
	var view := VIEWS[index]
	camera.global_position = view["eye"]
	camera.look_at(view["target"], Vector3.UP)
	camera.fov = view["fov"]
	label.text = "FREIGHT DISTRICT / %s\n1 Overview · 2 Rail Yard · 3 Freight Street · 4 Warehouses · 5 Silos · Tab Walkabout" % view["name"]
