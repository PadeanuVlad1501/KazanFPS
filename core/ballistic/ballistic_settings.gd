class_name BallisticSettings
extends Resource
## Ballistic mode tuning. Provisional defaults; edit ballistic_defaults.tres,
## never hardcode these values elsewhere. Units: seconds, credits, HP, meters.

@export_group("Rounds")
@export_range(1, 15, 1) var rounds_to_win: int = 5
## Hard cap including drawn rounds. At the cap the round-win leader wins, a tie is a match draw.
@export_range(1, 40, 1) var max_rounds: int = 13
@export var buy_time: float = 25.0
@export var combat_time: float = 150.0
@export var round_end_time: float = 5.0

@export_group("Economy")
@export var start_credits: int = 1000
@export var round_stipend: int = 500
@export var win_bonus: int = 150
@export var player_kill_reward: int = 250
@export var neutral_kill_reward: int = 100
@export var bounty_bonus: int = 300
## Free weapon every player owns each round (2 = Last Stand).
@export_range(1, 4, 1) var starter_weapon_slot: int = 2
## Price per catalog slot (1 reaper, 2 last_stand, 3 moonblade, 4 chimera). Starter is free.
@export var weapon_prices: Dictionary[int, int] = {1: 650, 2: 0, 3: 550, 4: 800}

@export_group("Bounty")
## 0 disables the approximate target-location reveal (default for split-screen fairness).
@export var bounty_reveal_interval: float = 0.0
@export var bounty_reveal_duration: float = 3.0

@export_group("Health")
@export var regeneration_enabled: bool = false
@export var regeneration_delay: float = 5.0
@export var regeneration_rate: float = 15.0

@export_group("Buy phase")
## Keep players inside their team buy zone (or this radius around spawn) during buy phase.
@export var leash_to_buy_zone: bool = true
@export var fallback_leash_radius: float = 6.0

@export_group("Neutral NPCs")
@export_range(0, 12, 1) var npc_count: int = 4
@export var npc_health: float = 60.0
@export var npc_damage: float = 12.0
@export var npc_attack_range: float = 26.0
@export var npc_aggro_range: float = 18.0
@export var npc_telegraph_time: float = 0.8
@export var npc_attack_cooldown: float = 1.8
@export var npc_move_speed: float = 4.5
@export var npc_think_rate: float = 6.0
## Max AI think() calls per physics tick across all bots (bounded AI cost).
@export_range(1, 12, 1) var npc_think_budget: int = 2
## Targets this far outside the neutral zone are abandoned and the bot returns.
@export var npc_leash_margin: float = 4.0
