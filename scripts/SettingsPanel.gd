extends Control
## Reusable settings UI, bound to the Settings autoload. Used both on the main
## menu and as the in-game Settings tab. Emits `back_pressed` when its optional
## Back button is used (only shown when `show_back` is true before _ready).

signal back_pressed

const ACCENT := Color(0.35, 0.78, 1.0)
const DIM := Color(0.6, 0.66, 0.78)

var show_back := false

var _res_option: OptionButton
var _mode_option: OptionButton

func _ready() -> void:
	_build()

func _build() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)

	box.add_child(_header("DISPLAY"))
	_mode_option = OptionButton.new()
	for m in Settings.WINDOW_MODES:
		_mode_option.add_item(m)
	_mode_option.selected = Settings.window_mode
	_mode_option.item_selected.connect(func(i):
		Settings.window_mode = i
		_res_option.disabled = (i == 2)
		Settings.apply_display()
		_save())
	box.add_child(_field("Window mode", _mode_option))

	_res_option = OptionButton.new()
	for r in Settings.RESOLUTIONS:
		_res_option.add_item("%d x %d" % [r.x, r.y])
	_res_option.selected = Settings.resolution_index
	_res_option.disabled = (Settings.window_mode == 2)
	_res_option.item_selected.connect(func(i):
		Settings.resolution_index = i
		Settings.apply_display()
		_save())
	box.add_child(_field("Resolution", _res_option))

	box.add_child(_header("AUDIO"))
	box.add_child(_slider_field("Master volume", 0.0, 1.0, 0.05, Settings.master_volume, true, func(v):
		Settings.master_volume = v
		Settings.apply_audio()
		_save()))
	box.add_child(_slider_field("SFX volume", 0.0, 1.0, 0.05, Settings.sfx_volume, true, func(v):
		Settings.sfx_volume = v
		Settings.apply_audio()
		_save()))
	box.add_child(_slider_field("Music volume", 0.0, 1.0, 0.05, Settings.music_volume, true, func(v):
		Settings.music_volume = v
		Settings.apply_audio()
		_save()))

	box.add_child(_header("CONTROLS"))
	box.add_child(_slider_field("Mouse sensitivity", 0.2, 3.0, 0.1, Settings.mouse_sensitivity, false, func(v):
		Settings.mouse_sensitivity = v
		_save()))

	box.add_child(_header("GRAPHICS"))
	var quality := OptionButton.new()
	for q in Settings.QUALITY_NAMES:
		quality.add_item(q)
	quality.selected = Settings.graphics_quality
	quality.item_selected.connect(func(i):
		Settings.graphics_quality = i
		Settings.apply_graphics()
		Settings.settings_changed.emit()
		_save())
	box.add_child(_field("Quality", quality))

	var cursor := CheckButton.new()
	cursor.button_pressed = Settings.custom_cursor
	cursor.toggled.connect(func(on):
		Settings.custom_cursor = on
		Settings.apply_cursor()
		_save())
	box.add_child(_field("Custom cursor", cursor))

	if show_back:
		box.add_child(HSeparator.new())
		var back := Button.new()
		back.text = "Back"
		back.pressed.connect(func(): back_pressed.emit())
		box.add_child(back)

func _save() -> void:
	Settings.save_settings()

# --- widget helpers ----------------------------------------------------------
func _header(text: String) -> Control:
	var vb := VBoxContainer.new()
	vb.add_child(HSeparator.new())
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", ACCENT)
	vb.add_child(l)
	return vb

func _field(title: String, control: Control) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", DIM)
	l.custom_minimum_size = Vector2(160, 0)
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row

func _slider_field(title: String, mn: float, mx: float, step: float, value: float, as_percent: bool, on_change: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", DIM)
	l.custom_minimum_size = Vector2(160, 0)
	row.add_child(l)

	var slider := HSlider.new()
	slider.min_value = mn
	slider.max_value = mx
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(0, 24)
	row.add_child(slider)

	var val := Label.new()
	val.custom_minimum_size = Vector2(56, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.text = ("%d%%" % round(value * 100)) if as_percent else ("%.1fx" % value)
	row.add_child(val)

	slider.value_changed.connect(func(v):
		val.text = ("%d%%" % round(v * 100)) if as_percent else ("%.1fx" % v)
		on_change.call(v))
	return row
