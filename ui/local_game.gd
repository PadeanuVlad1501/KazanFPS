class_name KazanLocalGame
extends Control
## Lobby owns device assignment and match settings; gameplay routes only by slot.
var registry := DeviceRegistry.new()
var settings: MatchSettings = (preload("res://core/match/match_defaults.tres") as MatchSettings).duplicate() as MatchSettings
var movement: MovementSettings = (preload("res://player/movement_defaults.tres") as MovementSettings).duplicate() as MovementSettings
var teams: Dictionary[int, int] = {}
var loadouts: Dictionary[int, int] = {}
var match_node: LocalMatch
var views: SplitScreenViews
var lobby: PanelContainer
var roster: Label
var mode_choice: OptionButton
var map_choice: OptionButton
var kill_choice: SpinBox
var respawn_choice: SpinBox
var time_choice: SpinBox
var start_button: Button
var render_choice: OptionButton
var placeholder_check: CheckButton
var vertical_check: CheckButton
var tuning_panel: PanelContainer
var audio_settings: GameAudioSettings
var row_box: VBoxContainer
var overlay: PanelContainer
var overlay_label: Label
var resume_button: Button
var rematch_button: Button
var in_pause: bool = false
var ended: bool = false
var message: String = ""
var debug_label: Label
var debug_enabled: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_lobby()
	Input.joy_connection_changed.connect(_joy_changed)
	_refresh_lobby()

func _build_lobby() -> void:
	lobby = PanelContainer.new()
	lobby.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	lobby.offset_left = -335
	lobby.offset_right = 335
	lobby.offset_top = -355
	lobby.offset_bottom = 355
	add_child(lobby)
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 22)
	lobby.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	var title := Label.new()
	title.text = "KAZANFPS  /  LOCAL ARENA"
	title.add_theme_font_size_override("font_size", 27)
	box.add_child(title)
	var hint := Label.new()
	hint.text = "Cross to join · Enter for keyboard/mouse · D-pad selects initial weapon\nSquare changes team · Circle leaves · Owner: Triangle mode, L1/R1 limit, Options start"
	hint.add_theme_font_size_override("font_size", 14)
	box.add_child(hint)
	mode_choice = OptionButton.new()
	mode_choice.add_item("Free-for-all", MatchSettings.Mode.FFA)
	mode_choice.add_item("Team Deathmatch", MatchSettings.Mode.TDM)
	mode_choice.add_item("Ballistic (2v2 rounds)", MatchSettings.Mode.BALLISTIC)
	mode_choice.select(settings.mode)
	_field(box, "Mode", mode_choice)
	mode_choice.item_selected.connect(func(index: int):
		_set_mode(index as MatchSettings.Mode)
	)
	map_choice = OptionButton.new()
	_field(box, "Map", map_choice)
	map_choice.item_selected.connect(func(index: int):
		settings.map_id = StringName(map_choice.get_item_metadata(index))
	)
	_refresh_maps()
	kill_choice = SpinBox.new()
	kill_choice.min_value = 5
	kill_choice.max_value = 100
	kill_choice.step = 1
	kill_choice.value = settings.kill_limit
	_field(box, "Kill target", kill_choice)
	kill_choice.value_changed.connect(func(value: float): settings.kill_limit = int(value))
	respawn_choice = SpinBox.new()
	respawn_choice.min_value = 1
	respawn_choice.max_value = 10
	respawn_choice.step = 0.5
	respawn_choice.value = settings.respawn_delay
	_field(box, "Respawn (s)", respawn_choice)
	respawn_choice.value_changed.connect(func(value: float): settings.respawn_delay = value)
	time_choice = SpinBox.new()
	time_choice.min_value = 0
	time_choice.max_value = 30
	time_choice.step = 1
	time_choice.value = settings.time_limit / 60.0
	_field(box, "Minutes (0 = off)", time_choice)
	time_choice.value_changed.connect(func(value: float): settings.time_limit = value * 60.0)
	render_choice = OptionButton.new()
	render_choice.add_item("Potato — 50%", 2)
	render_choice.add_item("Full resolution — 100%", 1)
	_field(box, "3D resolution", render_choice)
	placeholder_check = CheckButton.new()
	placeholder_check.text = "Allow temporary test weapons for missing scenes"
	placeholder_check.button_pressed = settings.allow_placeholders
	placeholder_check.toggled.connect(func(on: bool): settings.allow_placeholders = on)
	box.add_child(placeholder_check)
	var options := HBoxContainer.new()
	vertical_check = CheckButton.new()
	vertical_check.text = "Vertical split (2P)"
	options.add_child(vertical_check)
	var tuning := Button.new()
	tuning.text = "Input tuning"
	tuning.pressed.connect(_open_tuning)
	options.add_child(tuning)
	options.add_child(_audio_button())
	box.add_child(options)
	var kb := Button.new()
	kb.text = "Join keyboard and mouse"
	kb.pressed.connect(func(): join_device(DeviceRegistry.KEYBOARD))
	box.add_child(kb)
	row_box = VBoxContainer.new()
	box.add_child(row_box)
	roster = Label.new()
	roster.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(roster)
	start_button = Button.new()
	start_button.text = "Start match"
	start_button.pressed.connect(start_match)
	box.add_child(start_button)

func _set_mode(mode: MatchSettings.Mode) -> void:
	settings.mode = mode
	if mode_choice != null:
		mode_choice.select(mode)
	_refresh_maps()
	_default_teams()
	_refresh_lobby()

## Registered maps for the current mode; unavailable production maps are shown disabled.
func _refresh_maps() -> void:
	if map_choice == null:
		return
	map_choice.clear()
	var selected := MapRegistry.resolve(settings.map_id, settings.mode)
	for entry in MapRegistry.maps_for_mode(settings.mode):
		var available := MapRegistry.is_available(entry)
		map_choice.add_item(String(entry["name"]) + ("" if available else "  (unavailable: map PR pending)"))
		var index := map_choice.item_count - 1
		map_choice.set_item_metadata(index, String(entry["id"]))
		map_choice.set_item_disabled(index, not available)
		if entry["id"] == selected:
			map_choice.select(index)
	settings.map_id = selected

func _open_tuning() -> void:
	if is_instance_valid(tuning_panel):
		return
	tuning_panel = PanelContainer.new()
	tuning_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	tuning_panel.offset_left = -240
	tuning_panel.offset_right = 240
	tuning_panel.offset_top = -175
	tuning_panel.offset_bottom = 175
	add_child(tuning_panel)
	lobby.hide()
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 20)
	tuning_panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	_tuning_field(box, "Controller yaw (deg/s)", "yaw_rate", 80.0, 420.0, 10.0)
	_tuning_field(box, "Controller pitch (deg/s)", "pitch_rate", 60.0, 350.0, 10.0)
	_tuning_field(box, "Deadzone", "deadzone", 0.0, 0.45, 0.01)
	_tuning_field(box, "Aim assist (slowdown)", "aim_assist", 0.0, 0.5, 0.05)
	_tuning_field(box, "Mouse sensitivity", "mouse_sensitivity", 0.04, 0.5, 0.01)
	var close := Button.new()
	close.text = "Back to lobby"
	close.pressed.connect(func():
		tuning_panel.queue_free()
		tuning_panel = null
		lobby.show()
	)
	box.add_child(close)

func _tuning_field(box: VBoxContainer, title: String, property: String, low: float, high: float, step: float) -> void:
	var item := SpinBox.new()
	item.min_value = low
	item.max_value = high
	item.step = step
	item.value = float(movement.get(property))
	item.value_changed.connect(func(value: float): movement.set(property, value))
	_field(box, title, item)

func _audio_button() -> Button:
	var button := Button.new()
	button.text = "Audio settings"
	button.pressed.connect(_open_audio_settings)
	return button

func _open_audio_settings() -> void:
	if not is_instance_valid(audio_settings):
		audio_settings = GameAudioSettings.new()
		add_child(audio_settings)
	audio_settings.popup_centered()

func _field(parent: VBoxContainer, title: String, item: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	label.custom_minimum_size.x = 170
	row.add_child(label)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(item)
	parent.add_child(row)

func _default_teams() -> void:
	var ids := registry.slot_ids()
	for i in ids.size():
		teams[ids[i]] = 1 + (i % 2)

func join_device(device: int) -> int:
	if is_instance_valid(match_node):
		return 0
	var slot := registry.join(device)
	if slot > 0:
		loadouts[slot] = 2
		_default_teams()
		message = "Player %d joined" % slot
	_refresh_lobby()
	return slot

func _leave(slot: int) -> void:
	registry.leave(slot)
	teams.erase(slot)
	loadouts.erase(slot)
	_default_teams()
	_refresh_lobby()

func _valid_match() -> bool:
	if registry.slots.size() < 2 or not registry.all_connected():
		return false
	if settings.is_team_mode():
		if registry.slots.size() == 3:
			return false
		var one := 0
		var two := 0
		for slot in registry.slots:
			if teams.get(slot, 0) == 1:
				one += 1
			elif teams.get(slot, 0) == 2:
				two += 1
		return one == two and one > 0
	return true

func _refresh_lobby() -> void:
	if row_box == null:
		return
	for child in row_box.get_children():
		row_box.remove_child(child)
		child.queue_free()
	var catalog := WeaponCatalog.new()
	for slot in registry.slot_ids():
		var row := HBoxContainer.new()
		var label := Label.new()
		var device := registry.get_device(slot)
		label.text = "P%d   %s" % [slot, "Keyboard" if device == DeviceRegistry.KEYBOARD else "Controller %d" % device]
		label.custom_minimum_size.x = 176
		row.add_child(label)
		var choice := OptionButton.new()
		for i in range(1, 5):
			choice.add_item(String(catalog.get_weapon_id(i)).capitalize(), i)
		choice.select(loadouts.get(slot, 2) - 1)
		choice.item_selected.connect(func(index: int): loadouts[slot] = index + 1)
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(choice)
		if settings.is_team_mode():
			var team := Button.new()
			team.text = "Team %d" % teams[slot]
			team.pressed.connect(func():
				teams[slot] = 3 - teams[slot]
				_refresh_lobby()
			)
			row.add_child(team)
		var leave := Button.new()
		leave.text = "Leave"
		leave.pressed.connect(func(): _leave(slot))
		row.add_child(leave)
		row_box.add_child(row)
	start_button.disabled = not _valid_match()
	roster.text = message if _valid_match() else "Join 2–4 people. TDM and Ballistic require balanced teams of 1 or 2."
	if settings.mode == MatchSettings.Mode.BALLISTIC and _valid_match():
		roster.text = "Ballistic: rounds, credits, bounties, abilities and neutral sentries. Everyone starts with Last Stand; buy in the buy phase. Map: %s" % MapRegistry.display_name(settings.map_id)

func start_match() -> bool:
	if is_instance_valid(match_node) or not _valid_match():
		return false
	match_node = BallisticMatch.new() if settings.mode == MatchSettings.Mode.BALLISTIC else LocalMatch.new()
	match_node.movement = movement.duplicate() as MovementSettings
	match_node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(match_node)
	if not match_node.initialize(registry, teams, loadouts, settings):
		remove_child(match_node)
		match_node.queue_free()
		match_node = null
		return false
	match_node.match_finished.connect(_on_finished)
	views = SplitScreenViews.new()
	views.process_mode = Node.PROCESS_MODE_PAUSABLE
	views.render_shrink = render_choice.get_selected_id()
	views.split_vertical = vertical_check.button_pressed
	add_child(views)
	views.setup(match_node)
	debug_label = Label.new()
	debug_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	debug_label.offset_left = -180
	debug_label.offset_right = 180
	debug_label.offset_top = 3
	debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	debug_label.add_theme_constant_override("outline_size", 4)
	debug_label.add_theme_font_size_override("font_size", 14)
	debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	debug_label.visible = debug_enabled
	add_child(debug_label)
	lobby.hide()
	ended = false
	in_pause = false
	_get_capture()
	return true

func _get_capture() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if registry.slot_for(DeviceRegistry.KEYBOARD) > 0 and not in_pause and not ended and is_instance_valid(match_node) else Input.MOUSE_MODE_VISIBLE

func _owner_slot() -> int:
	var ids := registry.slot_ids()
	return 0 if ids.is_empty() else ids[0]

func _process(_delta: float) -> void:
	if debug_enabled and is_instance_valid(debug_label) and is_instance_valid(match_node):
		var parts: PackedStringArray = []
		for slot in registry.slot_ids():
			parts.append("P%d:D%d" % [slot, registry.get_device(slot)])
		debug_label.text = "%d FPS | %s" % [Engine.get_frames_per_second(), " ".join(parts)]

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3 and is_instance_valid(match_node):
		debug_enabled = not debug_enabled
		debug_label.visible = debug_enabled
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		var slot := registry.slot_for(event.device)
		if event is InputEventJoypadButton:
			var b := event as InputEventJoypadButton
			if b.pressed:
				if not is_instance_valid(match_node):
					_lobby_button(b, slot)
					get_viewport().set_input_as_handled()
					return
				if in_pause and slot == 0 and b.button_index == JOY_BUTTON_A and not registry.disconnected.is_empty():
					_rebind_first(event.device)
					get_viewport().set_input_as_handled()
					return
				if slot == _owner_slot() and b.button_index == JOY_BUTTON_START and not ended:
					if in_pause: _resume()
					else: _pause("Paused")
					get_viewport().set_input_as_handled()
					return
				if slot == _owner_slot() and (in_pause or ended):
					if b.button_index == JOY_BUTTON_B: _return_lobby()
					elif ended and b.button_index == JOY_BUTTON_A: _rematch()
					get_viewport().set_input_as_handled()
					return
		if is_instance_valid(match_node) and slot > 0:
			match_node.feed(event, slot)
		get_viewport().set_input_as_handled()
		return
	if not is_instance_valid(match_node):
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ENTER and registry.slot_for(DeviceRegistry.KEYBOARD) == 0:
			join_device(DeviceRegistry.KEYBOARD)
			get_viewport().set_input_as_handled()
		return
	var keyboard_slot := registry.slot_for(DeviceRegistry.KEYBOARD)
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE and not ended:
		if keyboard_slot == _owner_slot():
			if in_pause: _resume()
			else: _pause("Paused")
			get_viewport().set_input_as_handled()
			return
	if keyboard_slot > 0:
		match_node.feed(event, keyboard_slot)
		if not in_pause and not ended:
			get_viewport().set_input_as_handled()

func _lobby_button(button: InputEventJoypadButton, slot: int) -> void:
	if is_instance_valid(tuning_panel):
		if slot == _owner_slot() and button.button_index == JOY_BUTTON_B:
			tuning_panel.queue_free()
			tuning_panel = null
			lobby.show()
		return
	if slot == 0:
		if button.button_index == JOY_BUTTON_A:
			join_device(button.device)
		return
	match button.button_index:
		JOY_BUTTON_B: _leave(slot)
		JOY_BUTTON_DPAD_UP: loadouts[slot] = 1
		JOY_BUTTON_DPAD_RIGHT: loadouts[slot] = 2
		JOY_BUTTON_DPAD_DOWN: loadouts[slot] = 3
		JOY_BUTTON_DPAD_LEFT: loadouts[slot] = 4
		JOY_BUTTON_X:
			if settings.is_team_mode(): teams[slot] = 3 - teams[slot]
		JOY_BUTTON_Y:
			if slot == _owner_slot():
				_set_mode(((settings.mode + 1) % 3) as MatchSettings.Mode)
		JOY_BUTTON_LEFT_SHOULDER:
			if slot == _owner_slot(): kill_choice.value = maxf(5, kill_choice.value - 5)
		JOY_BUTTON_RIGHT_SHOULDER:
			if slot == _owner_slot(): kill_choice.value = minf(100, kill_choice.value + 5)
		JOY_BUTTON_START:
			if slot == _owner_slot(): start_match()
	if not is_instance_valid(match_node):
		_refresh_lobby()

func _joy_changed(device: int, connected: bool) -> void:
	if connected:
		return
	var slot := registry.slot_for(device)
	if slot == 0:
		return
	if not is_instance_valid(match_node):
		_leave(slot)
	else:
		registry.disconnect_device(device)
		match_node.players[slot].input.rebind(DeviceRegistry.UNBOUND)
		_pause("Controller disconnected from P%d. Press Cross on an unassigned controller to rebind." % slot)

func _rebind_first(device: int) -> void:
	var slot := registry.disconnected[0]
	if registry.rebind(slot, device):
		match_node.players[slot].input.rebind(device)
		if registry.all_connected():
			overlay_label.text = "Controller rebound to P%d. Resume when ready." % slot
		else:
			overlay_label.text = "Rebound P%d. Press Cross to rebind P%d." % [slot, registry.disconnected[0]]
		resume_button.disabled = not registry.all_connected()

func _build_overlay() -> void:
	if is_instance_valid(overlay):
		overlay.queue_free()
	overlay = PanelContainer.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	overlay.offset_left = -300
	overlay.offset_right = 300
	overlay.offset_top = -115
	overlay.offset_bottom = 115
	add_child(overlay)
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 20)
	overlay.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	overlay_label = Label.new()
	overlay_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(overlay_label)
	resume_button = Button.new()
	resume_button.text = "Resume (Options)"
	resume_button.pressed.connect(_resume)
	box.add_child(resume_button)
	box.add_child(_audio_button())
	rematch_button = Button.new()
	rematch_button.text = "Rematch (Cross)"
	rematch_button.pressed.connect(_rematch)
	box.add_child(rematch_button)
	var back := Button.new()
	back.text = "Return to lobby (Circle)"
	back.pressed.connect(_return_lobby)
	box.add_child(back)

func _pause(reason: String) -> void:
	if not is_instance_valid(match_node) or ended:
		return
	in_pause = true
	match_node.combat.accepting_damage = false
	match_node.flush_actions()
	get_tree().paused = true
	_build_overlay()
	overlay_label.text = reason
	resume_button.disabled = not registry.all_connected()
	rematch_button.hide()
	_get_capture()

func _resume() -> void:
	if not in_pause or not registry.all_connected() or ended:
		return
	for slot in registry.slot_ids():
		match_node.players[slot].input.rebind(registry.get_device(slot))
	match_node.flush_actions()
	match_node.combat.accepting_damage = match_node.damage_window_open()
	in_pause = false
	get_tree().paused = false
	if is_instance_valid(overlay):
		overlay.queue_free()
	_get_capture()

func _on_finished(winner: int) -> void:
	ended = true
	in_pause = false
	_build_overlay()
	var lines: PackedStringArray = []
	for slot in match_node.rules.scores:
		lines.append("P%d: %d kills" % [slot, match_node.rules.scores[slot]])
	var label := "Team %d wins" % winner if settings.mode == MatchSettings.Mode.TDM else "Player %d wins" % winner
	if match_node is BallisticMatch:
		var ballistic := match_node as BallisticMatch
		var wins := ballistic.round_rules.team_wins
		lines.clear()
		for slot in ballistic.players:
			lines.append("P%d: $%d" % [slot, ballistic.economy.get_credits(slot)])
		label = ("Team %d wins Ballistic %d–%d" % [winner, wins[winner], wins[3 - winner]]) if winner > 0 else ("Ballistic draw %d–%d" % [wins[1], wins[2]])
		overlay_label.text = label + "\n" + "   ·   ".join(lines)
		resume_button.hide()
		_get_capture()
		return
	overlay_label.text = label + "\n" + "   ·   ".join(lines)
	if settings.mode == MatchSettings.Mode.TDM:
		overlay_label.text += "\nTeam 1: %d  ·  Team 2: %d" % [match_node.rules.team_scores[1], match_node.rules.team_scores[2]]
	resume_button.hide()
	_get_capture()

func _return_lobby() -> void:
	get_tree().paused = false
	if is_instance_valid(debug_label):
		remove_child(debug_label)
		debug_label.queue_free()
		debug_label = null
	if is_instance_valid(views):
		remove_child(views)
		views.queue_free()
		views = null
	if is_instance_valid(match_node):
		match_node.flush_actions()
		remove_child(match_node)
		match_node.queue_free()
		match_node = null
	if is_instance_valid(overlay):
		overlay.queue_free()
	var lost := registry.disconnected.duplicate()
	for slot in lost:
		registry.leave(slot)
	_default_teams()
	in_pause = false
	ended = false
	lobby.show()
	_refresh_lobby()
	_get_capture()

func _rematch() -> void:
	if not ended:
		return
	_return_lobby()
	start_match()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(match_node) and not in_pause and not ended:
		_pause("Window lost focus — resume when ready")

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if get_tree() != null:
		get_tree().paused = false
