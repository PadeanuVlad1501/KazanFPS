class_name WeaponCatalog
extends Resource
## Fixed slot IDs are the shared manifest; no preload of future arsenal scenes.
## Every call creates a new, independent instance. Caller owns the returned node.

const SLOT_COUNT: int = 4
const WEAPON_IDS: Array[StringName] = [&"reaper", &"last_stand", &"moonblade", &"chimera"]
const IMPLEMENTATION_ROOT: String = "res://weapons/implementations/"


func get_weapon_id(slot: int) -> StringName:
	if slot < 1 or slot > SLOT_COUNT:
		return &""
	return WEAPON_IDS[slot - 1]


func get_scene_path(slot: int) -> String:
	var id := get_weapon_id(slot)
	if id == &"":
		return ""
	return IMPLEMENTATION_ROOT + String(id) + ".tscn"


func instantiate_weapon(slot: int) -> WeaponBase:
	var id := get_weapon_id(slot)
	if id == &"":
		return null
	var path := get_scene_path(slot)
	if ResourceLoader.exists(path, "PackedScene"):
		var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
		if packed != null:
			var instance := packed.instantiate()
			if instance is WeaponBase:
				var weapon := instance as WeaponBase
				weapon.weapon_id = id
				return weapon
			instance.free()
		push_warning("Invalid weapon scene root at %s; using NullWeapon" % path)
	var fallback := NullWeapon.new()
	fallback.weapon_id = id
	return fallback
