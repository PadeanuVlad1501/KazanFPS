class_name SceneArenaHost
extends MatchArena
## Hosts a registered map scene (or a procedural fixture) and gathers the
## shared map contract into plain data. The map itself stays script-light.
##
## Collected, in priority order:
## 1. `spawn_points`/`spawn_teams` arrays on the map root (GrayboxArena/MatchArena convention).
## 2. Ballistic groups: Node3D markers ballistic_team_{1,2}_spawn, ballistic_neutral_spawn;
##    Area3D ballistic_team_{1,2}_buy, ballistic_neutral_zone.
## 3. Fallback FFA/TDM marker groups: spawn_point / ffa_spawn (team 0), team_1_spawn, team_2_spawn.

const TEAM_SPAWN_GROUPS: Dictionary = {1: &"ballistic_team_1_spawn", 2: &"ballistic_team_2_spawn"}
const BUY_ZONE_GROUPS: Dictionary = {1: &"ballistic_team_1_buy", 2: &"ballistic_team_2_buy"}
const NEUTRAL_SPAWN_GROUP: StringName = &"ballistic_neutral_spawn"
const NEUTRAL_ZONE_GROUP: StringName = &"ballistic_neutral_zone"
const GENERIC_SPAWN_GROUPS: Dictionary = {0: [&"spawn_point", &"ffa_spawn"], 1: [&"team_1_spawn"], 2: [&"team_2_spawn"]}

var map_id: StringName = &""
var display_name: String = ""
var production: bool = false
var map_root: Node3D
var team_spawns: Dictionary[int, Array] = {1: [], 2: []}
var buy_zones: Dictionary[int, Array] = {1: [], 2: []}
var neutral_spawns: Array[Transform3D] = []
var neutral_zones: Array[Area3D] = []
var _pending_root: Node3D


func setup(id: StringName, label: String, is_production: bool, root: Node3D) -> void:
	map_id = id
	display_name = label
	production = is_production
	_pending_root = root


func _ready() -> void:
	if _pending_root != null:
		map_root = _pending_root
		_pending_root = null
		add_child(map_root)
		collect()


func collect() -> void:
	spawn_points.clear()
	spawn_teams.clear()
	team_spawns = {1: [], 2: []}
	buy_zones = {1: [], 2: []}
	neutral_spawns.clear()
	neutral_zones.clear()
	var root_points: Variant = map_root.get("spawn_points")
	if root_points is Array:
		var root_teams: Variant = map_root.get("spawn_teams")
		for i in (root_points as Array).size():
			spawn_points.append(root_points[i])
			spawn_teams.append(int(root_teams[i]) if root_teams is Array and i < (root_teams as Array).size() else 0)
	for team in [1, 2]:
		for node in _group(TEAM_SPAWN_GROUPS[team]):
			team_spawns[team].append(feet_transform(node))
		for node in _group(BUY_ZONE_GROUPS[team]):
			if node is Area3D:
				buy_zones[team].append(node)
	for node in _group(NEUTRAL_SPAWN_GROUP):
		neutral_spawns.append(feet_transform(node))
	for node in _group(NEUTRAL_ZONE_GROUP):
		if node is Area3D:
			neutral_zones.append(node)
	if spawn_points.is_empty():
		for team in GENERIC_SPAWN_GROUPS:
			for group in GENERIC_SPAWN_GROUPS[team]:
				for node in _group(group):
					spawn_points.append(feet_transform(node))
					spawn_teams.append(team)
	if spawn_points.is_empty():
		for team in [1, 2]:
			for point in team_spawns[team]:
				spawn_points.append(point)
				spawn_teams.append(team)
	for team in [1, 2]:
		if team_spawns[team].is_empty():
			for i in spawn_points.size():
				if spawn_teams[i] == team:
					team_spawns[team].append(spawn_points[i])


func has_ballistic_layout() -> bool:
	return not team_spawns[1].is_empty() and not team_spawns[2].is_empty()


func _group(group: StringName) -> Array[Node]:
	var result: Array[Node] = []
	if not is_inside_tree() or map_root == null:
		return result
	for node in get_tree().get_nodes_in_group(group):
		if node == map_root or map_root.is_ancestor_of(node):
			result.append(node)
	return result


## Upright feet transform (yaw only) from an authored marker.
static func feet_transform(node: Node) -> Transform3D:
	if not node is Node3D:
		return Transform3D.IDENTITY
	var t := (node as Node3D).global_transform
	var forward := -t.basis.orthonormalized().z
	forward.y = 0.0
	var yaw := atan2(-forward.x, -forward.z) if forward.length() > 0.01 else 0.0
	return Transform3D(Basis(Vector3.UP, yaw), t.origin)
