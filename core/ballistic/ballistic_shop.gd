class_name BallisticShop
extends RefCounted
## Data-driven buy list (weapons from BallisticSettings prices, abilities from
## AbilityCatalog). validate() is side-effect free; the match spends and grants
## only after it returns OK, which keeps every purchase atomic.

const OK: StringName = &"ok"
const ERR_PHASE: StringName = &"not_buy_phase"
const ERR_ZONE: StringName = &"outside_buy_zone"
const ERR_DEAD: StringName = &"not_alive"
const ERR_UNKNOWN: StringName = &"unknown_item"
const ERR_OWNED: StringName = &"already_owned"
const ERR_SLOTS: StringName = &"ability_slots_full"
const ERR_FUNDS: StringName = &"insufficient_credits"

const MESSAGES: Dictionary = {
	&"ok": "Purchased",
	&"not_buy_phase": "Buy phase only",
	&"outside_buy_zone": "Return to your buy zone",
	&"not_alive": "Unavailable",
	&"unknown_item": "Unknown item",
	&"already_owned": "Already owned",
	&"ability_slots_full": "Both ability slots are full",
	&"insufficient_credits": "Not enough credits",
}

## Each item: {id: StringName, kind: &"weapon"|&"ability", label: String, price: int, slot: int, active: bool}
var items: Array[Dictionary] = []


func build(settings: BallisticSettings, catalog: AbilityCatalog) -> void:
	items.clear()
	var weapons := WeaponCatalog.new()
	for slot in range(1, WeaponCatalog.SLOT_COUNT + 1):
		if slot == settings.starter_weapon_slot or not settings.weapon_prices.has(slot):
			continue
		var weapon_id := weapons.get_weapon_id(slot)
		items.append({
			"id": StringName("weapon_" + String(weapon_id)),
			"kind": &"weapon",
			"label": String(weapon_id).capitalize(),
			"price": maxi(0, settings.weapon_prices[slot]),
			"slot": slot,
			"active": false,
		})
	if catalog != null:
		for ability in catalog.abilities:
			if ability == null:
				continue
			items.append({
				"id": ability.id,
				"kind": &"ability",
				"label": ability.display_name,
				"price": maxi(0, ability.price),
				"slot": 0,
				"active": ability.active,
			})


func find(item_id: StringName) -> Dictionary:
	for item in items:
		if item["id"] == item_id:
			return item
	return {}


## buyer: {phase_ok: bool, in_zone: bool, alive: bool, credits: int,
##         owned_weapons: Array[int], abilities: PlayerAbilities}
func validate(item_id: StringName, buyer: Dictionary) -> StringName:
	var item := find(item_id)
	if item.is_empty():
		return ERR_UNKNOWN
	if not buyer.get("phase_ok", false):
		return ERR_PHASE
	if not buyer.get("alive", false):
		return ERR_DEAD
	if not buyer.get("in_zone", false):
		return ERR_ZONE
	if item["kind"] == &"weapon":
		var owned: Array = buyer.get("owned_weapons", [])
		if owned.has(item["slot"]):
			return ERR_OWNED
	else:
		var state: PlayerAbilities = buyer.get("abilities")
		if state == null:
			return ERR_UNKNOWN
		var reason := state.can_grant(item_id)
		if reason != OK:
			return reason
	if int(buyer.get("credits", 0)) < int(item["price"]):
		return ERR_FUNDS
	return OK
