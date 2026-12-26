class_name PlayerHud
extends Control
## Per-tile native-resolution overlay. Does not own gameplay state.
var top: Label
var right: Label
var bottom: Label
var center: Label
var crosshair: Label
var health_bar: ProgressBar
var player: KazanPlayer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top = _label(Vector2(12, 10), 18)
	right = _label(Vector2.ZERO, 16)
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -210
	right.offset_right = -12
	right.offset_top = 10
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom = _label(Vector2.ZERO, 15)
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 12
	bottom.offset_right = -12
	bottom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.offset_bottom = -8
	bottom.offset_top = -87
	center = _label(Vector2.ZERO, 20)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair = _label(Vector2.ZERO, 23)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.text = "+"
	health_bar = ProgressBar.new()
	health_bar.position = Vector2(12, 40)
	health_bar.size = Vector2(145, 8)
	health_bar.show_percentage = false
	health_bar.max_value = 150
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(health_bar)

func _label(at: Vector2, text_size: int) -> Label:
	var label := Label.new()
	label.position = at
	label.add_theme_font_size_override("font_size", text_size)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.95))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func refresh(rules: MatchRules) -> void:
	if not is_instance_valid(player) or top == null:
		return
	var hp := player.health
	var score: int = rules.scores.get(player.slot_id, 0)
	top.text = "P%d   %d HP" % [player.slot_id, ceili(hp.base_hp)]
	if hp.bonus_capacity > 0:
		top.text += " +%d" % ceili(hp.bonus_hp)
	if hp.poison_remaining > 0:
		top.text += "  POISON"
	if hp.protection_remaining > 0:
		top.text += "  SAFE"
	health_bar.max_value = hp.max_base_hp + hp.bonus_capacity
	health_bar.value = hp.base_hp + hp.bonus_hp
	right.text = "%d / %d kills" % [score, rules.settings.kill_limit]
	if rules.settings.mode == MatchSettings.Mode.TDM:
		right.text += "\nT1 %d  ·  T2 %d" % [rules.team_scores[1], rules.team_scores[2]]
	if rules.sudden_death:
		right.text += "\nSUDDEN DEATH"
	elif rules.settings.time_limit > 0:
		right.text += "\n%d:%02d" % [int(ceilf(rules.seconds_remaining)) / 60, int(ceilf(rules.seconds_remaining)) % 60]
	var weapon := player.inventory.get_active()
	if weapon != null:
		var state := weapon.get_hud_state()
		var ammo := "—" if int(state["ammo"]) < 0 else "%d/%d" % [state["ammo"], state["capacity"]]
		var cooldown := "Swap ready" if player.inventory.switch_remaining <= 0.0 else "Swap in %ds" % ceili(player.inventory.switch_remaining)
		var charge := "   CHARGE %d / %d%%" % [state["charge_stage"], roundi(float(state["charge_fraction"]) * 100.0)] if float(state["charge_fraction"]) > 0.0 or int(state["charge_stage"]) > 0 else ""
		if bool(state["ads"]):
			charge += "   ADS"
		var reload := "   RELOADING" if bool(state["reloading"]) else ""
		bottom.text = "%s  ·  %s%s%s\n%s\n%s" % [String(state["weapon_id"]).capitalize(), ammo, charge, reload, cooldown, state["status_text"]]
	crosshair.text = "×" if player.hit_marker_left > 0.0 else "+"
	crosshair.modulate = Color(1.0, 0.8, 0.35) if player.hit_marker_left > 0.0 else Color.WHITE
	crosshair.visible = hp.alive and rules.active
	if rules.settings.mode == MatchSettings.Mode.BALLISTIC:
		# Round/score/respawn text is drawn by BallisticHud (no respawns in Ballistic).
		right.text = ""
		center.text = ""
		crosshair.visible = hp.alive and not hp.downed and rules.active
		return
	center.text = "Respawn in %d" % ceili(player.death_left) if not hp.alive and rules.active else ""
