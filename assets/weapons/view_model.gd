class_name ArsenalViewModel
extends Node3D
## Owner-only, tick-driven animation; no independent simulation/input.
## Rig pose is camera-relative; visual muzzle never determines authoritative hits.

@export var melee: bool = false
@export var rest_position := Vector3(0.31, -0.29, -0.55)
@export var aim_position := Vector3(0.0, -0.16, -0.49)
@onready var rig: Node3D = $Rig
@onready var flash: MeshInstance3D = $Rig/Flash
@onready var charge: MeshInstance3D = $Rig/Charge
@onready var cylinder: Node3D = get_node_or_null("Rig/Cylinder")
var strike_left: float = 0.0
var strike_duration: float = 0.25
var heavy: bool = false
var aim_blend: float = 0.0
var cylinder_angle: float = 0.0


func _ready() -> void:
	# Material is instance-local: two players can charge to different stages.
	charge.material_override = charge.material_override.duplicate()
	flash.material_override = flash.material_override.duplicate()
	clear_pose()


static func charge_color(stage: int) -> Color:
	match stage:
		1: return Color(0.24, 0.85, 1.0)
		2: return Color(0.75, 0.28, 1.0)
		3: return Color(1.0, 0.75, 0.22)
		_: return Color(0.40, 0.92, 0.88)


func fire(duration: float, _swipe: bool, strong: bool = false) -> void:
	strike_duration = maxf(duration, 0.001)
	strike_left = strike_duration
	heavy = strong
	cylinder_angle += TAU / 5.0
	if not melee:
		var tint := Color(1.0, 0.31, 0.06) if heavy else Color(1.0, 0.82, 0.34)
		(flash.material_override as StandardMaterial3D).albedo_color = tint
		flash.scale = Vector3.ONE * (1.55 if heavy else 1.0)
		flash.show()


func clear_pose() -> void:
	strike_left = 0.0
	aim_blend = 0.0
	if is_instance_valid(rig):
		rig.position = rest_position
		rig.rotation = Vector3.ZERO
		flash.hide()
		charge.hide()


func advance(dt: float, ads: bool, reload_fraction: float, stage: int, charge_fraction: float) -> void:
	aim_blend = move_toward(aim_blend, 1.0 if ads else 0.0, dt * 10.0)
	var pos := rest_position.lerp(aim_position, aim_blend)
	var rot := Vector3.ZERO
	var attack_progress := 1.0 - strike_left / strike_duration
	if strike_left > 0.0:
		if melee:
			# Anticipation, fast cross-screen strike and return.
			var swing := sin(attack_progress * PI)
			rot = Vector3(-0.25 * swing, -1.30 * swing, -1.55 * swing)
			pos += Vector3(-0.66 * swing, 0.10 * swing, -0.15 * swing)
		else:
			var kick := pow(1.0 - attack_progress, 2.0) * (1.5 if heavy else 1.0)
			pos.z += 0.095 * kick
			rot.x = 0.17 * kick
		flash.visible = not melee and attack_progress * strike_duration < 0.055
	else:
		flash.hide()
	strike_left = maxf(0.0, strike_left - dt)
	if reload_fraction > 0.0:
		var dip := sin(reload_fraction * PI)
		pos.y -= 0.39 * dip
		rot.z += 0.60 * dip
		rot.x -= 0.35 * dip
	if charge_fraction > 0.0:
		pos.x += 0.12 * charge_fraction
		rot.z += 0.48 * charge_fraction
		rot.x += 0.22 * charge_fraction
	charge.visible = charge_fraction > 0.0
	if charge.visible:
		(charge.material_override as StandardMaterial3D).albedo_color = charge_color(stage)
		charge.scale = Vector3.ONE * (0.6 + charge_fraction * 1.5)
	rig.position = pos
	rig.rotation = rot
	if is_instance_valid(cylinder):
		cylinder.rotation.z = lerpf(cylinder.rotation.z, cylinder_angle, minf(dt * 18.0, 1.0))
