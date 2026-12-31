class_name SplitScreenViews
extends Control
## Each SubViewport renders one shared authoritative World3D.
var cameras: Dictionary[int, Camera3D] = {}
var huds: Dictionary[int, PlayerHud] = {}
var ballistic_huds: Dictionary[int, BallisticHud] = {}
var game_match: LocalMatch
var render_shrink: int = 2
var split_vertical: bool = false

func setup(match_node: LocalMatch) -> void:
	game_match = match_node
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slots: Array[int] = []
	for slot in game_match.players:
		slots.append(slot)
	slots.sort()
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 2)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var columns := 1 if slots.size() == 2 and not split_vertical else 2
	for start in range(0, slots.size(), columns):
		var row := HBoxContainer.new()
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 2)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(row)
		for column in range(columns):
			var index := start + column
			if index < slots.size():
				_create_tile(row, slots[index])
			else:
				var empty := ColorRect.new()
				empty.color = Color(0.04, 0.06, 0.08)
				empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(empty)
	_update_views()

func _create_tile(row: HBoxContainer, slot: int) -> void:
	var tile := Control.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tile)
	var container := SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.stretch_shrink = render_shrink
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(container)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(320, 180)
	viewport.own_world_3d = false
	viewport.audio_listener_enable_3d = false
	viewport.world_3d = game_match.get_world_3d()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.gui_disable_input = true
	container.add_child(viewport)
	var camera := Camera3D.new()
	camera.near = 0.035
	camera.far = 120.0
	camera.fov = 75.0
	# Layer 1 = world, 2–5 bodies, 6–9 owner-only weapon viewmodels.
	var mask := 1 | (1 << (4 + slot))
	for other in game_match.players:
		if other != slot:
			mask |= (1 << other)
	camera.cull_mask = mask
	viewport.add_child(camera)
	camera.current = true
	cameras[slot] = camera
	var hud := PlayerHud.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.player = game_match.players[slot]
	tile.add_child(hud)
	huds[slot] = hud
	if game_match is BallisticMatch:
		var overlay := BallisticHud.new()
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.game_match = game_match as BallisticMatch
		overlay.slot = slot
		tile.add_child(overlay)
		ballistic_huds[slot] = overlay
	if game_match.rules.settings.brainrot_effects:
		var brainrot := ReaperBrainrotHud.new()
		brainrot.name = "ReaperBrainrotHud"
		brainrot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tile.add_child(brainrot)
		brainrot.bind_inventory(hud.player.inventory)

func _process(_delta: float) -> void:
	_update_views()

func _update_views() -> void:
	if not is_instance_valid(game_match):
		return
	for slot in cameras:
		var player := game_match.players[slot]
		cameras[slot].global_transform = game_match.view_transform(slot)
		cameras[slot].fov = player.ads_fov
		huds[slot].refresh(game_match.rules)
		if ballistic_huds.has(slot):
			ballistic_huds[slot].refresh()
