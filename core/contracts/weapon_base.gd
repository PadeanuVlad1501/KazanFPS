class_name WeaponBase
extends Node3D
## Base for all weapon scene roots. Core calls step_input only when equipped/alive.
## Overrides of equip/unequip should call super; cancel_actions must never fire.

@export var weapon_id: StringName = &"null"
## Optional visual-only child; descendants receive the owner's viewmodel layer.
@export var view_model_path: NodePath = NodePath("ViewModel")

var context: WeaponContext = null
var equipped: bool = false


func _ready() -> void:
	visible = equipped


func equip(ctx: WeaponContext) -> void:
	context = ctx
	equipped = ctx != null
	visible = equipped
	if equipped:
		var view_model := get_node_or_null(view_model_path)
		if view_model != null:
			_set_view_layer(view_model, ctx.get_owner_view_layer_mask())


func unequip() -> void:
	cancel_actions()
	equipped = false
	visible = false
	context = null


func step_input(_frame: InputFrame, _delta: float) -> void:
	pass


func cancel_actions() -> void:
	# ADS-off restores the owning camera's normal FOV in the production context.
	if context != null:
		context.request_ads(false, 75.0)


func reset_for_spawn() -> void:
	cancel_actions()


func get_modifiers() -> WeaponModifiers:
	return WeaponModifiers.new()


func get_hud_state() -> Dictionary:
	return {
		"weapon_id": weapon_id,
		"ammo": -1,
		"capacity": -1,
		"reloading": false,
		"ads": false,
		"charge_stage": 0,
		"charge_fraction": 0.0,
		"can_attack": false,
		"status_text": "",
	}


func _set_view_layer(node: Node, mask: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = mask
	for child in node.get_children():
		_set_view_layer(child, mask)
