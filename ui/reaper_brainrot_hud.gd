class_name ReaperBrainrotHud
extends Control
## Native-resolution overlay clipped to the associated split-screen tile.

const REAPER_ID: StringName = &"reaper"
const EQUIP_TIME: float = 2.0
const DEATH_TIME: float = 1.5
const FADE_IN: float = 0.12
const FADE_OUT: float = 0.25
const WARNING_COLOR := Color(1.0, 0.8, 0.26)
const DEATH_COLOR := Color(1.0, 0.34, 0.4)

var equip_banner: Label
var death_banner: Label
var _equip_left: float = 0.0
var _death_left: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	equip_banner = _make_banner("ATENȚIE: SLĂBICIUNE RISING ⚠", WARNING_COLOR)
	death_banner = _make_banner("SLAB SLAB SLAB SLAB — LMAO LMAO LMAO LMAO", DEATH_COLOR)
	resized.connect(_layout)
	_layout()
	_update_effects()

func bind_inventory(inventory: WeaponInventory) -> void:
	inventory.weapon_equipped.connect(_on_weapon_equipped)
	inventory.weapon_unequipped_on_death.connect(_on_weapon_unequipped_on_death)
	# Match initialization equips loadouts before the split-screen tiles exist.
	var active := inventory.get_active()
	if active != null and active.equipped:
		_on_weapon_equipped(active.weapon_id)

func _on_weapon_equipped(weapon_id: StringName) -> void:
	if weapon_id == REAPER_ID:
		_equip_left = EQUIP_TIME
		_update_effects()

func _on_weapon_unequipped_on_death(weapon_id: StringName) -> void:
	if weapon_id == REAPER_ID:
		_death_left = DEATH_TIME
		_update_effects()

func _process(delta: float) -> void:
	_equip_left = maxf(0.0, _equip_left - delta)
	_death_left = maxf(0.0, _death_left - delta)
	_update_effects()

func _update_effects() -> void:
	equip_banner.visible = _equip_left > 0.0
	death_banner.visible = _death_left > 0.0
	death_banner.modulate.a = clampf(minf((DEATH_TIME - _death_left) / FADE_IN, _death_left / FADE_OUT), 0.0, 1.0)
	set_process(equip_banner.visible or death_banner.visible)
	queue_redraw()

func _make_banner(message: String, ink: Color) -> Label:
	var label := Label.new()
	label.text = message
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = 2
	label.add_theme_color_override("font_color", ink)
	add_child(label)
	return label

func _layout() -> void:
	var width := minf(size.x * 0.94, 740.0)
	var font_size := clampi(roundi(width / 21.0), 14, 34)
	var height := font_size * 3.0
	equip_banner.add_theme_font_size_override("font_size", font_size)
	death_banner.add_theme_font_size_override("font_size", font_size)
	equip_banner.position = Vector2((size.x - width) * 0.5, size.y * 0.30 - height * 0.5)
	death_banner.position = Vector2((size.x - width) * 0.5, size.y * 0.70 - height * 0.5)
	equip_banner.size = Vector2(width, height)
	death_banner.size = Vector2(width, height)
	queue_redraw()

func _draw() -> void:
	if death_banner.visible:
		var alpha := death_banner.modulate.a
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.01, 0.04, 0.45 * alpha))
		_draw_panel(death_banner, Color(0.13, 0.02, 0.05, 0.95 * alpha), DEATH_COLOR * Color(1, 1, 1, alpha))
	if equip_banner.visible:
		_draw_panel(equip_banner, Color(0.12, 0.08, 0.02, 0.96), WARNING_COLOR)

func _draw_panel(label: Label, background: Color, border: Color) -> void:
	var panel := label.get_rect()
	draw_rect(panel, background)
	draw_rect(panel, border, false, 2.0)
