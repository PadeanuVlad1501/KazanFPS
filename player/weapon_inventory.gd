class_name WeaponInventory
extends Node3D
signal weapon_changed(slot: int, modifiers: WeaponModifiers)
signal weapon_equipped(weapon_id: StringName)
signal weapon_unequipped_on_death(weapon_id: StringName)
const SWITCH_COOLDOWN: float = 60.0
var weapons: Dictionary[int, WeaponBase] = {}
var active_slot: int = 0
var switch_remaining: float = 0.0
var context: WeaponContext
var catalog := WeaponCatalog.new()
## Ballistic: slots owned this round. Empty = every slot (FFA/TDM unchanged).
var allowed_slots: Array[int] = []

func initialize(ctx: WeaponContext, initial_slot: int, use_placeholders: bool) -> void:
	context = ctx
	for slot in range(1, 5):
		var weapon := catalog.instantiate_weapon(slot)
		if weapon is NullWeapon and use_placeholders:
			weapon.free()
			weapon = CorePlaceholderWeapon.new()
			weapon.weapon_id = catalog.get_weapon_id(slot)
		if weapon != null:
			weapons[slot] = weapon
			add_child(weapon)
	active_slot = clampi(initial_slot, 1, 4)
	switch_remaining = 0.0
	_equip_active()

func get_active() -> WeaponBase:
	return weapons.get(active_slot)

func get_modifiers() -> WeaponModifiers:
	var weapon := get_active()
	return weapon.get_modifiers() if weapon != null else WeaponModifiers.new()

func try_switch(slot: int) -> bool:
	if slot == active_slot or switch_remaining > 0.0 or not weapons.has(slot) or context == null or not context.is_active():
		return false
	if not allowed_slots.is_empty() and not allowed_slots.has(slot):
		return false
	var old := get_active()
	if old != null:
		old.unequip()
	active_slot = slot
	switch_remaining = SWITCH_COOLDOWN
	_equip_active()
	weapon_changed.emit(active_slot, get_modifiers())
	return true

## Ballistic buy phase only: equip a purchased/starter weapon without starting
## the swap lock. Modifiers are replaced atomically via weapon_changed.
func force_equip(slot: int) -> bool:
	if not weapons.has(slot) or context == null:
		return false
	if slot == active_slot:
		return true
	var old := get_active()
	if old != null:
		old.unequip()
	active_slot = slot
	_equip_active()
	weapon_changed.emit(active_slot, get_modifiers())
	return true

func tick(delta: float) -> void:
	switch_remaining = maxf(0.0, switch_remaining - delta)

func process_frame(frame: InputFrame, delta: float) -> void:
	if frame.select_slot > 0 and try_switch(frame.select_slot):
		# Never transfer an attack/release from the previous weapon on the swap tick.
		return
	var weapon := get_active()
	if weapon != null and weapon.equipped:
		weapon.step_input(frame, delta)

func cancel_actions() -> void:
	var weapon := get_active()
	if weapon != null:
		weapon.cancel_actions()

func on_death() -> void:
	var weapon := get_active()
	if weapon != null:
		var was_equipped := weapon.equipped
		weapon.unequip()
		if was_equipped:
			weapon_unequipped_on_death.emit(weapon.weapon_id)

func reset_for_spawn() -> void:
	for weapon in weapons.values():
		weapon.reset_for_spawn()
	_equip_active()

func _equip_active() -> void:
	var active := get_active()
	if active != null:
		active.equip(context)
		if active.equipped:
			weapon_equipped.emit(active.weapon_id)
