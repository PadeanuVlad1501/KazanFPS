class_name NullWeapon
extends WeaponBase
## Safe fallback for arsenal scenes not implemented/loaded yet. Never attacks.

func get_hud_state() -> Dictionary:
	var state := super.get_hud_state()
	state["status_text"] = "Weapon implementation pending"
	return state
