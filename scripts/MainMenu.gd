extends Control
## Main menu: title, three save-slot cards, Settings and Quit. Chooses which
## slot to load before switching to the game scene (res://scenes/Main.tscn).

const ACCENT := Color(0.35, 0.78, 1.0)
const GOLD := Color(1.0, 0.82, 0.35)
const CRYSTAL := Color(0.72, 0.55, 1.0)
const DIM := Color(0.6, 0.66, 0.78)
const OK := Color(0.45, 0.9, 0.55)
const BAD := Color(0.9, 0.45, 0.45)

var _slots_box: VBoxContainer
var _settings_overlay: Control = null

func _ready() -> void:
	_build()

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.043, 0.059, 0.11)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(560, 0)
	col.add_theme_constant_override("separation", 10)
	center.add_child(col)

	var title := Label.new()
	title.text = "STELLAR FORGE"
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)

	var sub := Label.new()
	sub.text = "Space Mining Colony — choose a save slot"
	sub.add_theme_color_override("font_color", DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)

	col.add_child(HSeparator.new())

	_slots_box = VBoxContainer.new()
	_slots_box.add_theme_constant_override("separation", 10)
	col.add_child(_slots_box)
	_refresh_slots()

	col.add_child(HSeparator.new())

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	col.add_child(buttons)

	var settings_btn := Button.new()
	settings_btn.text = "Settings"
	settings_btn.custom_minimum_size = Vector2(160, 40)
	settings_btn.pressed.connect(_open_settings)
	buttons.add_child(settings_btn)

	var quit_btn := Button.new()
	quit_btn.text = "Quit"
	quit_btn.custom_minimum_size = Vector2(160, 40)
	quit_btn.pressed.connect(func(): get_tree().quit())
	buttons.add_child(quit_btn)

func _refresh_slots() -> void:
	for c in _slots_box.get_children():
		c.queue_free()
	for slot in range(1, Game.SLOT_COUNT + 1):
		_slots_box.add_child(_build_slot_card(slot))

func _build_slot_card(slot: int) -> Control:
	var summary := Game.slot_summary(slot)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.086, 0.106, 0.176, 0.95)
	sb.border_color = Color(0.2, 0.28, 0.42)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)

	var head := Label.new()
	head.text = "Slot %d" % slot
	head.add_theme_font_size_override("font_size", 18)
	head.add_theme_color_override("font_color", GOLD)
	info.add_child(head)

	var detail := Label.new()
	detail.add_theme_color_override("font_color", DIM)
	if summary.exists:
		detail.text = "Ore %s  ·  ★ %d Shards  ·  ✦ %d Reincarnations  ·  %s played" % [
			Game.fmt(summary.ore), summary.star_shards, summary.reincarnations,
			Game.fmt_time(summary.play_time)]
	else:
		detail.text = "Empty — start a new colony"
	info.add_child(detail)

	if summary.exists:
		var cont := Button.new()
		cont.text = "Continue"
		cont.custom_minimum_size = Vector2(120, 40)
		cont.pressed.connect(func(): _play(slot))
		row.add_child(cont)

		var del := Button.new()
		del.text = "Delete"
		del.custom_minimum_size = Vector2(90, 40)
		del.add_theme_color_override("font_color", BAD)
		del.pressed.connect(func(): _confirm_delete(slot))
		row.add_child(del)
	else:
		var new_btn := Button.new()
		new_btn.text = "New Colony"
		new_btn.custom_minimum_size = Vector2(140, 40)
		new_btn.add_theme_color_override("font_color", OK)
		new_btn.pressed.connect(func(): _play(slot))
		row.add_child(new_btn)

	return panel

func _play(slot: int) -> void:
	Game.start_slot(slot)
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _confirm_delete(slot: int) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Delete Slot %d?" % slot
	dialog.dialog_text = "This permanently erases the colony in slot %d." % slot
	dialog.confirmed.connect(func():
		Game.delete_slot(slot)
		_refresh_slots())
	add_child(dialog)
	dialog.popup_centered()

func _open_settings() -> void:
	if _settings_overlay != null and is_instance_valid(_settings_overlay):
		return
	var dim := Control.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.16, 0.99)
	sb.border_color = Color(0.24, 0.32, 0.48)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(560, 480)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	var title := Label.new()
	title.text = "SETTINGS"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", ACCENT)
	vb.add_child(title)

	var sp: Control = load("res://scripts/SettingsPanel.gd").new()
	sp.show_back = true
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.back_pressed.connect(_close_settings)
	vb.add_child(sp)

	add_child(dim)
	_settings_overlay = dim

func _close_settings() -> void:
	if _settings_overlay != null and is_instance_valid(_settings_overlay):
		_settings_overlay.queue_free()
	_settings_overlay = null
