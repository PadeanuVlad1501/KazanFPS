class_name BallisticRoundRules
extends RefCounted
## Pure round state machine: BUY -> COMBAT -> ROUND_END -> (next BUY | MATCH_END).
## Timers advance only through tick(), i.e. simulation time; pause freezes them.

enum Phase { IDLE, BUY, COMBAT, ROUND_END, MATCH_END }

var settings: BallisticSettings = BallisticSettings.new()
var phase: Phase = Phase.IDLE
var phase_remaining: float = 0.0
var combat_elapsed: float = 0.0
var round_number: int = 0
var rounds_played: int = 0
var team_wins: Dictionary[int, int] = {1: 0, 2: 0}
var draws: int = 0
var last_round_winner: int = -1
var last_round_reason: String = ""
var match_winner: int = 0
var match_over: bool = false


func start(config: BallisticSettings) -> void:
	settings = config
	phase = Phase.IDLE
	phase_remaining = 0.0
	round_number = 0
	rounds_played = 0
	team_wins = {1: 0, 2: 0}
	draws = 0
	last_round_winner = -1
	last_round_reason = ""
	match_winner = 0
	match_over = false


func begin_round() -> bool:
	if match_over or phase == Phase.BUY or phase == Phase.COMBAT:
		return false
	round_number += 1
	phase = Phase.BUY
	phase_remaining = settings.buy_time
	combat_elapsed = 0.0
	last_round_winner = -1
	last_round_reason = ""
	return true


## Advances the active timer. Returns the phase that just expired, or IDLE.
func tick(delta: float) -> Phase:
	if delta <= 0.0 or phase in [Phase.IDLE, Phase.MATCH_END]:
		return Phase.IDLE
	phase_remaining = maxf(0.0, phase_remaining - delta)
	if phase == Phase.COMBAT:
		combat_elapsed += delta
	if phase_remaining > 0.0:
		return Phase.IDLE
	var expired := phase
	match phase:
		Phase.BUY:
			phase = Phase.COMBAT
			phase_remaining = settings.combat_time
		Phase.ROUND_END:
			if match_over:
				phase = Phase.MATCH_END
	return expired


## Ends the current combat once. winner_team 0 = draw (no round win awarded).
func finish_round(winner_team: int, reason: String) -> bool:
	if phase != Phase.COMBAT:
		return false
	rounds_played += 1
	last_round_winner = winner_team
	last_round_reason = reason
	if winner_team in [1, 2]:
		team_wins[winner_team] += 1
	else:
		draws += 1
	phase = Phase.ROUND_END
	phase_remaining = settings.round_end_time
	if winner_team in [1, 2] and team_wins[winner_team] >= settings.rounds_to_win:
		match_over = true
		match_winner = winner_team
	elif rounds_played >= settings.max_rounds:
		match_over = true
		match_winner = 1 if team_wins[1] > team_wins[2] else (2 if team_wins[2] > team_wins[1] else 0)
	return true


## Timeout resolution: more standing players, then larger summed health fraction, else draw.
## `stats` maps team -> {"standing": int, "health": float}.
static func resolve_timeout(stats: Dictionary) -> int:
	var one: Dictionary = stats.get(1, {})
	var two: Dictionary = stats.get(2, {})
	var standing_one := int(one.get("standing", 0))
	var standing_two := int(two.get("standing", 0))
	if standing_one != standing_two:
		return 1 if standing_one > standing_two else 2
	var health_one := float(one.get("health", 0.0))
	var health_two := float(two.get("health", 0.0))
	if absf(health_one - health_two) > 0.0001:
		return 1 if health_one > health_two else 2
	return 0
