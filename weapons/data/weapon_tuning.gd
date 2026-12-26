class_name ArsenalTuning
extends Resource
## Read-only during a match. Only tuning lives here, never player-owned state.

@export_group("Shared")
@export var capacity: int = -1
@export var damage: float = 0.0
@export var recovery: float = 0.0
@export var range_m: float = 0.0
@export var reload_time: float = 0.0
@export var fire_animation: float = 0.25
@export_group("Melee")
@export var sweep_angle: float = 0.0
@export var poison_duration: float = 0.0
@export var poison_dps: float = 0.0
@export var bonus_health: float = 0.0
@export var walk_speed: float = -1.0
@export var sprint_speed: float = -1.0
@export var crouch_speed: float = -1.0
@export_group("Gun")
@export var pellets: int = 1
@export var boosted_damage: float = 0.0
@export var spread: float = 0.0
@export var ads_spread: float = 0.0
@export var ads_fov: float = 75.0
@export var sniper_cost: int = 0
@export var sniper_damage: float = 0.0
@export var sniper_recovery: float = 0.0
@export var sniper_range: float = 0.0
@export_group("Charge")
@export var stage_one: float = 0.0
@export var stage_two: float = 0.0
@export var stage_three: float = 0.0
@export var stage_one_damage: float = 0.0
@export var stage_two_damage: float = 0.0
@export var projectile_damage: float = 0.0
@export var projectile_speed: float = 0.0
@export var projectile_lifetime: float = 0.0
