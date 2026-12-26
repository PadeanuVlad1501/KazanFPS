class_name BallisticEconomy
extends RefCounted
## Central authoritative credit ledger. Every award carries a unique key, so
## poison ticks, delayed projectiles, revives and simultaneous deaths can never
## pay the same event twice. Spending is all-or-nothing.

signal credits_changed(player_id: int, credits: int)

var credits: Dictionary[int, int] = {}
var _paid: Dictionary[String, bool] = {}
## Chronological record: {player, amount, key, reason}. Negative amount = spend.
var history: Array[Dictionary] = []


func start(ids: Array[int], start_credits: int) -> void:
	credits.clear()
	_paid.clear()
	history.clear()
	for id in ids:
		credits[id] = maxi(0, start_credits)


func get_credits(player_id: int) -> int:
	return credits.get(player_id, 0)


func was_paid(key: String) -> bool:
	return _paid.has(key)


## Returns true only the first time `key` is awarded to a known player.
func award(player_id: int, amount: int, key: String, reason: String = "") -> bool:
	if not credits.has(player_id) or amount <= 0 or key.is_empty() or _paid.has(key):
		return false
	_paid[key] = true
	credits[player_id] += amount
	history.append({"player": player_id, "amount": amount, "key": key, "reason": reason})
	credits_changed.emit(player_id, credits[player_id])
	return true


func can_afford(player_id: int, amount: int) -> bool:
	return credits.has(player_id) and amount >= 0 and credits[player_id] >= amount


func try_spend(player_id: int, amount: int, reason: String = "") -> bool:
	if not can_afford(player_id, amount):
		return false
	if amount == 0:
		return true
	credits[player_id] -= amount
	history.append({"player": player_id, "amount": -amount, "key": "", "reason": reason})
	credits_changed.emit(player_id, credits[player_id])
	return true
