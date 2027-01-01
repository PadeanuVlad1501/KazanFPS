class_name GameAudioSettings
extends AcceptDialog

var _master_bus: int = 0
var _output: OptionButton
var _volume: HSlider
var _value_label: Label
var _test_button: Button
var _preview: AudioStreamPlayer

func _ready() -> void:
	title = "Audio settings"
	ok_button_text = "Done"
	exclusive = true
	transient = true
	_master_bus = AudioServer.get_bus_index(&"Master")

	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 340
	box.add_theme_constant_override("separation", 12)
	add_child(box)

	var output_label := Label.new()
	output_label.text = "Output device"
	box.add_child(output_label)
	_output = OptionButton.new()
	_output.item_selected.connect(_set_output)
	box.add_child(_output)

	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Label.new()
	label.text = "Master volume"
	row.add_child(label)
	_value_label = Label.new()
	_value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_value_label)

	_volume = HSlider.new()
	_volume.max_value = 100
	_volume.step = 1
	if not AudioServer.is_bus_mute(_master_bus):
		_volume.value = db_to_linear(AudioServer.get_bus_volume_db(_master_bus)) * 100.0
	box.add_child(_volume)

	_test_button = Button.new()
	_test_button.text = "Play test sound"
	box.add_child(_test_button)

	_preview = AudioStreamPlayer.new()
	_preview.bus = &"Master"
	_preview.stream = ArsenalAudio.CLIPS[&"energy"]
	add_child(_preview)
	_test_button.pressed.connect(_play_preview)
	_volume.value_changed.connect(_set_volume)
	visibility_changed.connect(_on_visibility_changed)
	_refresh_controls(_volume.value)

func _set_volume(percent: float) -> void:
	AudioServer.set_bus_volume_db(_master_bus, linear_to_db(maxf(percent / 100.0, 0.01)))
	AudioServer.set_bus_mute(_master_bus, percent == 0.0)
	_refresh_controls(percent)

func _refresh_controls(percent: float) -> void:
	_value_label.text = "%d%%" % int(percent)
	_test_button.disabled = percent == 0.0

func _play_preview() -> void:
	_preview.stop()
	_preview.play()

func _refresh_outputs() -> void:
	var current := AudioServer.output_device
	_output.clear()
	for device in AudioServer.get_output_device_list():
		_output.add_item(device)
		if device == current:
			_output.select(_output.item_count - 1)

func _set_output(index: int) -> void:
	_preview.stop()
	AudioServer.output_device = _output.get_item_text(index)

func _on_visibility_changed() -> void:
	if visible:
		_refresh_outputs()
		_volume.grab_focus()
	else:
		_preview.stop()
