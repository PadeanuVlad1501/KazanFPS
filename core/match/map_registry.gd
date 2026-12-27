class_name MapRegistry
extends RefCounted
## Lobby/match map registration. Production scenes are referenced by path only
## and loaded when selected (ResourceLoader.exists + load), never preloaded, so
## a pending map PR can never break parsing. Unavailable maps are listed but
## disabled in the lobby.

const GRAYBOX: StringName = &"graybox"
const FOUNDRY: StringName = &"foundry"
const FREIGHT_DISTRICT: StringName = &"freight_district"
const BALLISTIC_DISTRICT: StringName = &"ballistic_district"
const BALLISTIC_FIXTURE: StringName = &"ballistic_fixture"


static func entries() -> Array[Dictionary]:
	var ffa_tdm: Array[int] = [MatchSettings.Mode.FFA, MatchSettings.Mode.TDM]
	var ballistic: Array[int] = [MatchSettings.Mode.BALLISTIC]
	return [
		{"id": GRAYBOX, "name": "Core test graybox (fixture)", "path": "", "modes": ffa_tdm, "production": false},
		{"id": FOUNDRY, "name": "The Foundry", "path": "res://maps/foundry/foundry.tscn", "modes": ffa_tdm, "production": true},
		{"id": FREIGHT_DISTRICT, "name": "Freight District", "path": "res://maps/freight_district.tscn", "modes": ffa_tdm, "production": true},
		{"id": BALLISTIC_DISTRICT, "name": "Ballistic District", "path": "res://maps/ballistic_district.tscn", "modes": ballistic, "production": true},
		{"id": BALLISTIC_FIXTURE, "name": "Ballistic test fixture (temporary)", "path": "", "modes": ballistic, "production": false},
	]


static func get_entry(id: StringName) -> Dictionary:
	for entry in entries():
		if entry["id"] == id:
			return entry
	return {}


static func is_available(entry: Dictionary) -> bool:
	if entry.is_empty():
		return false
	var path: String = entry["path"]
	return path.is_empty() or ResourceLoader.exists(path, "PackedScene")


static func supports(id: StringName, mode: int) -> bool:
	var entry := get_entry(id)
	return not entry.is_empty() and (entry["modes"] as Array).has(mode)


static func maps_for_mode(mode: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in entries():
		if (entry["modes"] as Array).has(mode):
			result.append(entry)
	return result


## FFA/TDM keep Foundry as their production default, graybox as a fallback;
## Ballistic prefers Ballistic District and falls back to the labeled fixture.
static func default_map(mode: int) -> StringName:
	if mode == MatchSettings.Mode.BALLISTIC:
		return BALLISTIC_DISTRICT if is_available(get_entry(BALLISTIC_DISTRICT)) else BALLISTIC_FIXTURE
	return FOUNDRY if is_available(get_entry(FOUNDRY)) else GRAYBOX


static func resolve(id: StringName, mode: int) -> StringName:
	if id == &"" or not supports(id, mode) or not is_available(get_entry(id)):
		return default_map(mode)
	return id


static func display_name(id: StringName) -> String:
	var entry := get_entry(id)
	return entry["name"] if not entry.is_empty() else String(id)


static func create_arena(id: StringName, mode: int) -> MatchArena:
	var resolved := resolve(id, mode)
	if resolved == GRAYBOX:
		var graybox := GrayboxArena.new()
		graybox.name = "GrayboxArena"
		return graybox
	var entry := get_entry(resolved)
	var root: Node3D = null
	if resolved == BALLISTIC_FIXTURE:
		root = BallisticFixtureArena.new()
	else:
		var packed := ResourceLoader.load(entry["path"], "PackedScene") as PackedScene
		if packed != null:
			var instance := packed.instantiate()
			if instance is Node3D:
				root = instance
			elif instance != null:
				instance.free()
	if root == null:
		var fallback := BALLISTIC_FIXTURE if mode == MatchSettings.Mode.BALLISTIC else GRAYBOX
		push_warning("Map %s failed to load; using %s" % [resolved, fallback])
		return create_arena(fallback, mode)
	# Maps already implementing MatchArena (e.g. Foundry) need no host in FFA/TDM.
	if root is MatchArena and mode != MatchSettings.Mode.BALLISTIC:
		root.name = "TheFoundry" if resolved == FOUNDRY else String(resolved).to_pascal_case()
		return root as MatchArena
	root.name = String(resolved).to_pascal_case()
	var host := SceneArenaHost.new()
	host.name = "MapHost"
	host.setup(resolved, entry["name"], entry["production"], root)
	return host
