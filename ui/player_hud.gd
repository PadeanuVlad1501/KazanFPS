class_name PlayerHud
extends Control
## Per-tile native-resolution overlay. Presentation reads authoritative state.
const PANEL := Color(0.035, 0.05, 0.065, 0.86)
const HP_COLOR := Color(0.37, 0.91, 0.61)
const BONUS_COLOR := Color(0.93, 0.76, 0.30)
const HIT_COLOR := Color(1.0, 0.78, 0.32)
var top: Label
var right: Label
var bottom: Label
var status: Label
var center: Label
var kill_notice: Label
var damage_notice: Label
var player: KazanPlayer
var _active := false
var _previous_score: int = -1
var _previous_damage: float = -1.0
var _damage_left := 0.0
var _damage_amount := 0.0
var _kill_left := 0.0
var _kills := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top = _label(18)
	status = _label(13)
	right = _label(15)
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom = _label(16)
	center = _label(23)
	center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kill_notice = _label(18)
	kill_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kill_notice.add_theme_color_override("font_color", HIT_COLOR)
	damage_notice = _label(16)
	damage_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	damage_notice.add_theme_color_override("font_color", Color(1.0, 0.43, 0.37))
	resized.connect(_layout)
	_layout()

func _label(text_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", text_size)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.95))
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(label)
	return label

func _layout() -> void:
	if top == null:
		return
	var hx := minf(224.0, size.x * 0.49)
	var rx := minf(175.0, size.x * 0.45)
	top.position = Vector2(16, 11)
	top.size = Vector2(maxf(0.0, hx - 16), 24)
	status.position = Vector2(16, 48)
	status.size = Vector2(maxf(0.0, hx - 16), 20)
	right.position = Vector2(size.x - rx, 12)
	right.size = Vector2(maxf(0.0, rx - 16), 65)
	bottom.position = Vector2(16, size.y - 71)
	bottom.size = Vector2(maxf(0.0, minf(size.x - 32, 352)), 66)
	center.position = Vector2.ZERO
	center.size = size
	kill_notice.position = Vector2(0, size.y * 0.5 - 52)
	kill_notice.size = Vector2(size.x, 28)
	damage_notice.position = Vector2(0, size.y * 0.5 + 22)
	damage_notice.size = Vector2(size.x, 25)
	queue_redraw()

func _process(delta: float) -> void:
	_damage_left = maxf(0.0, _damage_left - delta)
	_kill_left = maxf(0.0, _kill_left - delta)

func refresh(rules: MatchRules) -> void:
	if not is_instance_valid(player) or top == null:
		return
	var hp := player.health
	var score: int = rules.scores.get(player.slot_id, 0)
	if _previous_score >= 0 and score > _previous_score:
		_kills = score - _previous_score
		_kill_left = 0.9
	_previous_score = score
	# Actual damage only: no red flash when unequipping Reaper or healing.
	if _previous_damage >= 0.0 and hp.damage_taken_total > _previous_damage + 0.0001:
		if _damage_left <= 0.0:
			_damage_amount = 0.0
		_damage_amount += hp.damage_taken_total - _previous_damage
		_damage_left = 0.42
	_previous_damage = hp.damage_taken_total
	_active = rules.active and hp.alive and not hp.downed
	top.text = "P%d  •  %d HP" % [player.slot_id, ceili(hp.base_hp)]
	if hp.bonus_capacity > 0:
		top.text += "  +%d" % ceili(hp.bonus_hp)
	status.text = "POISONED" if hp.poison_remaining > 0.0 else ("SPAWN PROTECTED" if hp.protection_remaining > 0.0 else "")
	status.modulate = Color(0.68, 0.97, 0.36) if hp.poison_remaining > 0.0 else Color(0.69, 0.84, 0.89)
	if rules.settings.mode == MatchSettings.Mode.TDM:
		right.text = "TEAM %d  ·  %d/%d\nT1 %d  :  T2 %d" % [player.team_id, rules.team_scores.get(player.team_id, 0), rules.settings.kill_limit, rules.team_scores[1], rules.team_scores[2]]
	else:
		right.text = "KILLS  %d/%d" % [score, rules.settings.kill_limit]
	if rules.sudden_death:
		right.text += "\nSUDDEN DEATH"
	elif rules.settings.time_limit > 0:
		var seconds := ceili(rules.seconds_remaining)
		right.text += "\n%d:%02d" % [floori(seconds / 60.0), seconds % 60]
	var weapon := player.inventory.get_active()
	if weapon != null:
		var state := weapon.get_hud_state()
		var ammo := "MELEE" if int(state["ammo"]) < 0 else "%d / %d" % [state["ammo"], state["capacity"]]
		var cooldown := "SWAP READY" if player.inventory.switch_remaining <= 0.0 else "SWAP IN %ds" % ceili(player.inventory.switch_remaining)
		var detail := String(state["status_text"])
		if float(state["charge_fraction"]) > 0.0:
			detail = "CHARGE %d/3  •  %d%%" % [state["charge_stage"], roundi(float(state["charge_fraction"]) * 100.0)]
		elif bool(state["ads"]):
			detail = ("ADS  •  " + detail) if not detail.is_empty() else "ADS"
		bottom.text = "%s  //  %s\n%s%s" % [String(state["weapon_id"]).to_upper(), ammo, cooldown, ("  •  " + detail) if not detail.is_empty() else ""]
	# BallisticHud owns round score, elimination and self-revive banners.
	if rules.settings.mode == MatchSettings.Mode.BALLISTIC:
		right.text = ""
		center.text = ""
	else:
		center.text = "RESPAWN IN %d" % ceili(player.death_left) if not hp.alive and rules.active else ""
	kill_notice.text = ("ELIMINATION" if _kills == 1 else "%d ELIMINATIONS" % _kills) if _kill_left > 0.0 and rules.active else ""
	damage_notice.text = "−%d HP" % ceili(_damage_amount) if _damage_left > 0.0 and _active else ""
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(player) or not is_instance_valid(player.health) or size.x < 40.0 or size.y < 100.0:
		return
	var hp := player.health
	var hx := minf(224.0, size.x * 0.49)
	var rx := minf(175.0, size.x * 0.45)
	draw_rect(Rect2(8, 8, hx, 65), PANEL)
	draw_rect(Rect2(8, 8, 4, 65), player.player_color)
	if not right.text.is_empty():
		draw_rect(Rect2(size.x - rx - 8, 8, rx, 68), PANEL)
	draw_rect(Rect2(8, size.y - 76, minf(size.x - 16, 368), 68), PANEL)
	draw_rect(Rect2(8, size.y - 76, 4, 68), player.player_color)
	var bar_width := maxf(0.0, hx - 20)
	var bonus_width := bar_width * hp.bonus_capacity / maxf(1.0, hp.max_base_hp + hp.bonus_capacity)
	var base_width := bar_width - bonus_width
	draw_rect(Rect2(16, 38, base_width, 7), Color(0.16, 0.23, 0.22))
	draw_rect(Rect2(16, 38, base_width * clampf(hp.base_hp / maxf(hp.max_base_hp, 1.0), 0.0, 1.0), 7), HP_COLOR)
	if bonus_width > 0.0:
		draw_rect(Rect2(16 + base_width, 38, bonus_width, 7), Color(0.30, 0.25, 0.13))
		draw_rect(Rect2(16 + base_width, 38, bonus_width * clampf(hp.bonus_hp / maxf(hp.bonus_capacity, 1.0), 0.0, 1.0), 7), BONUS_COLOR)
	if not _active:
		return
	var middle := size * 0.5
	var hit := player.hit_marker_left > 0.0
	for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var axis: Vector2 = dir.rotated(PI / 4.0) if hit else dir
		draw_line(middle + axis * 4.0, middle + axis * 10.0, Color(0.0, 0.0, 0.0, 0.85), 4.0)
		draw_line(middle + axis * 4.0, middle + axis * 10.0, HIT_COLOR if hit else Color.WHITE, 2.0)
	if _damage_left > 0.0:
		var alpha := minf(0.70, _damage_left * 1.4) * clampf(_damage_amount / 10.0, 0.25, 1.0)
		var tint := Color(1.0, 0.17, 0.12, alpha)
		draw_rect(Rect2(0, 0, size.x, 5), tint)
		draw_rect(Rect2(0, size.y - 5, size.x, 5), tint)
		draw_rect(Rect2(0, 0, 5, size.y), tint)
		draw_rect(Rect2(size.x - 5, 0, 5, size.y), tint)
