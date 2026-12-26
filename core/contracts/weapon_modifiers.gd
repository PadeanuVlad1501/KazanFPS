class_name WeaponModifiers
extends Resource
## Immutable by convention: each get_modifiers() returns a fresh snapshot.
## -1 means the movement component uses its normal default.

@export var bonus_health: float = 0.0
@export var walk_speed_override: float = -1.0
@export var sprint_speed_override: float = -1.0
@export var crouch_speed_override: float = -1.0
