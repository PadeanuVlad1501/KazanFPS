class_name BallisticBounty
extends RefCounted
## One opposing target per player per round. Deterministic and balanced: the
## members of a team cover every enemy, rotating each round. Targets are never
## reassigned mid-round; a claim succeeds at most once per owner per round.

var round_number: int = 0
var targets: Dictionary[int, int] = {}
var claimed: Dictionary[int, bool] = {}


func assign(round_index: int, teams: Dictionary[int, int]) -> void:
	round_number = round_index
	targets.clear()
	claimed.clear()
	var members: Dictionary[int, Array] = {1: [], 2: []}
	for id in teams:
		var team: int = teams[id]
		if members.has(team):
			members[team].append(id)
	for team in members:
		members[team].sort()
	for team in [1, 2]:
		var own: Array = members[team]
		var enemies: Array = members[3 - team]
		if enemies.is_empty():
			continue
		var offset := maxi(0, round_index - 1) % enemies.size()
		for i in own.size():
			targets[own[i]] = enemies[(i + offset) % enemies.size()]


func get_target(owner_id: int) -> int:
	return targets.get(owner_id, 0)


func is_claimed(owner_id: int) -> bool:
	return claimed.get(owner_id, false)


## True exactly once, when `killer_id` credibly killed its own assigned target.
## Neutral NPC IDs are never assigned, so neutral kills can never qualify.
func claim(killer_id: int, victim_id: int) -> bool:
	if not targets.has(killer_id) or targets[killer_id] != victim_id or claimed.has(killer_id):
		return false
	claimed[killer_id] = true
	return true
