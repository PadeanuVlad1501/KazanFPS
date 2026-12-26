class_name AbilityCatalog
extends Resource
## Ordered list of purchasable abilities. Edit ability_catalog.tres to tune.

const DOUBLE_JUMP: StringName = &"double_jump"
const DASH: StringName = &"dash"
const WALLRUN: StringName = &"wallrun"
const EXTRA_HEALTH: StringName = &"extra_health"
const SELF_REVIVE: StringName = &"self_revive"
const KILL_RELOAD: StringName = &"kill_reload"
const LIFESTEAL: StringName = &"lifesteal"
const PHASE_SHIFT: StringName = &"phase_shift"
const DECOY: StringName = &"decoy"

@export var abilities: Array[AbilityDefinition] = []


func get_ability(id: StringName) -> AbilityDefinition:
	for ability in abilities:
		if ability != null and ability.id == id:
			return ability
	return null


func has_ability(id: StringName) -> bool:
	return get_ability(id) != null


static func load_default() -> AbilityCatalog:
	return load("res://core/ballistic/ability_catalog.tres") as AbilityCatalog
