class_name InputFrame
extends RefCounted
## One per-player physics-tick snapshot. Core input adapters own normalization/edges.

var move: Vector2 = Vector2.ZERO
var look: Vector2 = Vector2.ZERO
var primary_pressed: bool = false
var primary_held: bool = false
var primary_released: bool = false
var secondary_pressed: bool = false
var secondary_held: bool = false
var secondary_released: bool = false
var reload_pressed: bool = false
var jump_pressed: bool = false
var sprint_held: bool = false
var crouch_pressed: bool = false
var pause_pressed: bool = false
## 0 = no request; 1–4 = direct weapon selection.
var select_slot: int = 0
