extends Node3D
## Map-only visual review scene. No player or weapon simulation.
@onready var camera: Camera3D = $Camera3D
@onready var label: Label = $CanvasLayer/Label

const VIEWS: Array[Dictionary] = [
	{"name": "Overview", "eye": Vector3(32, 39, 38), "target": Vector3(0, 0, 0), "fov": 65.0},
	{"name": "Casting hall", "eye": Vector3(-26, 1.65, 17), "target": Vector3(-5, 2.3, -1), "fov": 78.0},
	{"name": "Cooling gallery", "eye": Vector3(17, 4.65, 3.5), "target": Vector3(-8, 3.8, 0), "fov": 76.0},
	{"name": "Control gantry", "eye": Vector3(-5.3, 6.45, 0), "target": Vector3(16, 3.8, -3), "fov": 76.0},
]


func _ready() -> void:
	_show_view(0)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_4:
		_show_view(event.physical_keycode - KEY_1)


func _show_view(index: int) -> void:
	var view := VIEWS[index]
	camera.global_position = view["eye"]
	camera.look_at(view["target"])
	camera.fov = view["fov"]
	label.text = "THE FOUNDRY / %s\n1 Overview  ·  2 Casting  ·  3 Cooling  ·  4 Gantry" % view["name"]
