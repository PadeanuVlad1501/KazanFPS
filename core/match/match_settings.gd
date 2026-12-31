class_name MatchSettings
extends Resource

enum Mode { FFA, TDM, BALLISTIC }
@export var mode: Mode = Mode.FFA
@export_range(5, 100, 1) var kill_limit: int = 25
@export_range(1.0, 10.0, 0.5) var respawn_delay: float = 3.0
@export_range(0.0, 1800.0, 60.0) var time_limit: float = 0.0
@export var friendly_fire: bool = false
@export var spawn_protection: float = 1.0
@export var regeneration_delay: float = 5.0
@export var regeneration_rate: float = 15.0
@export var allow_placeholders: bool = false
@export var brainrot_effects: bool = false
## Explicit test-only graybox override for FFA/TDM (legacy core smoke).
var use_graybox_fixture: bool = false
## MapRegistry id; empty selects the mode default (see core/match/map_registry.gd).
@export var map_id: StringName = &""

func is_team_mode() -> bool:
	return mode != Mode.FFA
