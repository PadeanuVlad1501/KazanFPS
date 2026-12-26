class_name BallisticHud
extends Control
## Per-tile Ballistic overlay: round/phase timer, score, credits, bounty,
## ability slots/cooldowns, buy menu and downed/eliminated banners.
## Reads BallisticMatch.hud_snapshot() only; never drives the simulation.

var game_match: BallisticMatch
var slot: int = 0
var round_label: Label
var feed_label: Label
var econ_label: Label
var ability_label: Label
var shop_label: Label
var banner: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	round_label = _label(17, HORIZONTAL_ALIGNMENT_CENTER)
	round_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	round_label.offset_left = -170
	round_label.offset_right = 170
	round_label.offset_top = 6
	feed_label = _label(12, HORIZONTAL_ALIGNMENT_CENTER)
	feed_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	feed_label.offset_left = -220
	feed_label.offset_right = 220
	feed_label.offset_top = 62
	econ_label = _label(15, HORIZONTAL_ALIGNMENT_RIGHT)
	econ_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	econ_label.offset_left = -230
	econ_label.offset_right = -12
	econ_label.offset_top = 10
	ability_label = _label(14, HORIZONTAL_ALIGNMENT_RIGHT)
	ability_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ability_label.offset_left = -300
	ability_label.offset_right = -12
	ability_label.offset_top = -52
	ability_label.offset_bottom = -8
	ability_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	shop_label = _label(12, HORIZONTAL_ALIGNMENT_LEFT)
	shop_label.position = Vector2(12, 58)
	banner = _label(20, HORIZONTAL_ALIGNMENT_CENTER)
	banner.set_anchors_preset(Control.PRESET_CENTER)
	banner.offset_left = -260
	banner.offset_right = 260
	banner.offset_top = 30
	banner.offset_bottom = 110


func _label(text_size: int, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", text_size)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.95))
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


static func _clock(seconds: float) -> String:
	var whole := int(ceilf(maxf(0.0, seconds)))
	return "%d:%02d" % [whole / 60, whole % 60]


func refresh() -> void:
	if not is_instance_valid(game_match) or not game_match.players.has(slot) or round_label == null:
		return
	var s := game_match.hud_snapshot(slot)
	var phase: int = s["phase"]
	var wins: Dictionary = s["wins"]
	var phase_text := ""
	match phase:
		BallisticRoundRules.Phase.BUY:
			phase_text = "BUY PHASE %s" % _clock(s["time_left"])
		BallisticRoundRules.Phase.COMBAT:
			phase_text = "COMBAT %s" % _clock(s["time_left"])
		BallisticRoundRules.Phase.ROUND_END:
			phase_text = "ROUND OVER"
		_:
			phase_text = "MATCH OVER"
	var mine: int = s["team"]
	round_label.text = "ROUND %d · %s\nYOU %d – %d OPP  ·  to %d" % [s["round"], phase_text, wins[mine], wins[3 - mine], s["rounds_to_win"]]
	feed_label.text = "\n".join(s["feed"])
	var bounty_text := "BOUNTY —"
	var target: int = s["bounty_target"]
	if target > 0:
		if s["bounty_claimed"]:
			bounty_text = "BOUNTY P%d CLAIMED" % target
		elif not s["bounty_target_alive"] and phase == BallisticRoundRules.Phase.COMBAT:
			bounty_text = "BOUNTY P%d LOST" % target
		else:
			bounty_text = "BOUNTY P%d  +$%d" % [target, s["bounty_reward"]]
		if not String(s["bounty_reveal"]).is_empty():
			bounty_text += "\nTARGET %s" % s["bounty_reveal"]
	econ_label.text = "$%d\n%s\nSentries %d" % [s["credits"], bounty_text, s["npcs_alive"]]
	var keyboard := game_match.players[slot].input != null and game_match.players[slot].input.device == DeviceRegistry.KEYBOARD
	var keys := ["Q", "E"] if keyboard else ["L1", "R1"]
	var parts: PackedStringArray = []
	var slots: Array = s["slots"]
	for i in slots.size():
		var entry: Dictionary = slots[i]
		var cooldown: float = entry["cooldown"]
		parts.append("[%s] %s%s" % [keys[i], entry["label"], (" %ds" % ceili(cooldown)) if cooldown > 0.0 else ""])
	var passives: PackedStringArray = s["passives"]
	ability_label.text = "  ".join(parts) + ("\n" + " · ".join(passives) if not passives.is_empty() else "")
	if phase == BallisticRoundRules.Phase.BUY:
		var lines: PackedStringArray = []
		var nav := "Up/Down · F buy · G swap slots" if keyboard else "Up/Down · Triangle buy · Circle swap"
		lines.append("SHOP")
		var items: Array = s["shop_items"]
		var cursor: int = s["shop_index"]
		# Compact 6-row window so the menu fits a 2x2 tile above the weapon HUD.
		var first := clampi(cursor - 2, 0, maxi(0, items.size() - 6))
		var last := mini(items.size(), first + 6)
		if first > 0:
			lines.append("  ...")
		for i in range(first, last):
			var item: Dictionary = items[i]
			var mark := "OWNED" if item["owned"] else ("$%d" % item["price"])
			lines.append("%s %s  %s" % [">" if i == cursor else " ", item["label"], mark])
		if last < items.size():
			lines.append("  ...")
		lines.append(nav)
		if not String(s["shop_message"]).is_empty():
			lines.append(String(s["shop_message"]))
		if not s["in_buy_zone"]:
			lines.append("Return to your buy zone")
		shop_label.text = "\n".join(lines)
		shop_label.visible = true
	else:
		shop_label.visible = false
	if s["downed"]:
		banner.text = "DOWNED — reviving in %.1fs\nAny damage finishes you" % s["revive_left"]
	elif not s["alive"]:
		var mate: int = s["spectating"]
		banner.text = "ELIMINATED" + (("\nSpectating P%d" % mate) if mate > 0 else "")
	elif s["phased"]:
		banner.text = "PHASED"
	elif phase == BallisticRoundRules.Phase.ROUND_END:
		var winner: int = s["last_winner"]
		banner.text = ("ROUND DRAW" if winner <= 0 else ("ROUND WON" if winner == mine else "ROUND LOST")) + "\n" + String(s["last_reason"])
	else:
		banner.text = ""
