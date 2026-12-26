class_name DamageEvent
extends RefCounted
## Source attribution and requested damage only; the combat service authorizes it.
## Never mutate an event after handing it to the service.

var source_id: int = 0
var weapon_id: StringName = &""
var amount: float = 0.0
var hit_position: Vector3 = Vector3.ZERO
var poison_duration: float = 0.0
var poison_dps: float = 0.0
