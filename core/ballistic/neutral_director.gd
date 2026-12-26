class_name NeutralDirector
extends Node3D
## Owns the round's neutral NPCs in the single shared world. AI cost is bounded:
## every bot thinks ~npc_think_rate times per second, but never more than
## npc_think_budget think() calls happen in one physics tick. No per-viewport AI.
## NPCs do not respawn within a round.

signal npc_died(npc_id: int, source_id: int, weapon_id: StringName)

var settings: BallisticSettings
var combat: LocalCombatService
var spawns: Array[Transform3D] = []
var zones: Array[Area3D] = []
var effects_parent: Node3D
var bots: Dictionary[int, NeutralBot] = {}
var active: bool = false:
	set(value):
		active = value
		for bot in bots.values():
			if is_instance_valid(bot) and bot.is_alive():
				bot.active = value
				if not value:
					bot.telegraph_left = 0.0
var _order: Array[int] = []
var _cursor: int = 0
var _budget_accumulator: float = 0.0


func spawn_round() -> void:
	clear()
	if settings == null or settings.npc_count <= 0:
		return
	var points: Array[Transform3D] = spawns.duplicate()
	if points.is_empty():
		for area in zones:
			points.append(Transform3D(Basis.IDENTITY, ZoneUtil.center(area)))
	if points.is_empty():
		push_warning("Ballistic map has no ballistic_neutral_spawn markers or neutral zone; no NPCs spawned")
		return
	for i in settings.npc_count:
		var id := NeutralBot.ID_BASE + 1 + i
		var base: Transform3D = points[i % points.size()]
		var ring := i / points.size()
		if ring > 0:
			# More bots than markers: offset extras around the marker, never stacked.
			var angle := TAU * float(i) / float(settings.npc_count)
			base.origin += Vector3(cos(angle), 0.0, sin(angle)) * 1.4 * ring
		var bot := NeutralBot.new()
		bot.name = "Neutral%d" % id
		bot.configure(id, settings, combat, _zone_for(base.origin), effects_parent)
		add_child(bot)
		bot.global_transform = base
		bot.home = base.origin
		bot.active = active
		bot.died.connect(_on_bot_died)
		bots[id] = bot
		_order.append(id)


func clear() -> void:
	for bot in bots.values():
		if is_instance_valid(bot):
			remove_child(bot)
			bot.queue_free()
	bots.clear()
	_order.clear()
	_cursor = 0
	_budget_accumulator = 0.0


func _zone_for(point: Vector3) -> Area3D:
	for area in zones:
		if ZoneUtil.contains(area, point, 0.5):
			return area
	return zones[0] if not zones.is_empty() else null


func get_bot(id: int) -> NeutralBot:
	var bot: NeutralBot = bots.get(id)
	return bot if is_instance_valid(bot) else null


func is_alive(id: int) -> bool:
	var bot := get_bot(id)
	return bot != null and bot.is_alive()


func alive_count() -> int:
	var count := 0
	for bot in bots.values():
		if is_instance_valid(bot) and bot.is_alive():
			count += 1
	return count


func _physics_process(delta: float) -> void:
	if not active or _order.is_empty():
		return
	var interval := 1.0 / maxf(0.5, settings.npc_think_rate)
	_budget_accumulator += delta * settings.npc_think_rate * float(_order.size())
	var calls := mini(int(_budget_accumulator), settings.npc_think_budget)
	_budget_accumulator = minf(_budget_accumulator - float(calls), float(settings.npc_think_budget))
	for i in calls:
		var id := _order[_cursor % _order.size()]
		_cursor = (_cursor + 1) % _order.size()
		var bot := get_bot(id)
		if bot != null:
			bot.think(interval)


func _on_bot_died(id: int, source: int, weapon: StringName) -> void:
	npc_died.emit(id, source, weapon)
