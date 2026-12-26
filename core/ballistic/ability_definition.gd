class_name AbilityDefinition
extends Resource
## Data-only description of one purchasable Ballistic ability. Runtime state
## lives in PlayerAbilities; never mutate a definition during a match.

@export var id: StringName = &""
@export var display_name: String = ""
@export var short_name: String = ""
@export_multiline var description: String = ""
@export var price: int = 0
## Active abilities occupy one of two slots (L1/R1, Q/E). Passives do not.
@export var active: bool = false
@export var cooldown: float = 0.0
@export var duration: float = 0.0
## Generic magnitude: extra jumps, HP, heal, reload fraction, chain limit.
@export var amount: float = 0.0
## Generic speed: dash speed, wall-jump push, decoy run speed.
@export var speed: float = 0.0
