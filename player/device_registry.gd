class_name DeviceRegistry
extends RefCounted
## Keyboard/mouse is a single virtual device; controller device IDs stay exact.
const KEYBOARD: int = -1
const UNBOUND: int = -2
var slots: Dictionary[int, int] = {}
var disconnected: Array[int] = []

func join(device: int) -> int:
	if device < KEYBOARD or slot_for(device) != 0:
		return 0
	for slot in range(1, 5):
		if not slots.has(slot):
			slots[slot] = device
			return slot
	return 0

func leave(slot: int) -> void:
	slots.erase(slot)
	disconnected.erase(slot)

func slot_for(device: int) -> int:
	if device < KEYBOARD:
		return 0
	for slot in slots:
		if slots[slot] == device:
			return slot
	return 0

func disconnect_device(device: int) -> int:
	var slot := slot_for(device)
	if slot > 0:
		slots[slot] = UNBOUND
		if not disconnected.has(slot):
			disconnected.append(slot)
	return slot

func rebind(slot: int, device: int) -> bool:
	if not disconnected.has(slot) or device < KEYBOARD or slot_for(device) != 0:
		return false
	slots[slot] = device
	disconnected.erase(slot)
	return true

func slot_ids() -> Array[int]:
	var ids: Array[int] = []
	for slot in slots:
		ids.append(slot)
	ids.sort()
	return ids

func all_connected() -> bool:
	return disconnected.is_empty()

func get_device(slot: int) -> int:
	return slots.get(slot, UNBOUND)
