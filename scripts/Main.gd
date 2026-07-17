extends Control
## Stellar Forge - UI controller. Builds the entire interface in code and
## refreshes it from the Game singleton each frame.

const ACCENT := Color(0.35, 0.78, 1.0)
const GOLD := Color(1.0, 0.82, 0.35)
const DIM := Color(0.6, 0.66, 0.78)
const OK := Color(0.45, 0.9, 0.55)
const BAD := Color(0.9, 0.45, 0.45)

# Cached UI references, refreshed in _process.
var _ore_label: Label
var _rate_label: Label
var _click_power_label: Label
var _mine_button: Button
var _clicks_label: Label
var _time_label: Label
var _shard_label: Label
var _offline_label: Label

var _prestige_button: Button
var _prestige_info: Label

# Per-generator row widgets.
var _gen_rows: Array = []       # each: {button, count, output, cost}
# Per-upgrade row widgets.
var _up_rows: Array = []        # each: {panel, button, cost}

var _float_container: Control   # for the floating "+N" click feedback

func _ready() -> void:
	_build_ui()
	Game.state_changed.connect(_refresh)
	Game.prestiged.connect(_on_prestiged)
	_refresh()

# --- UI construction ---------------------------------------------------------
func _build_ui() -> void:
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("margin_left", 16)
	root.add_theme_constant_override("margin_right", 16)
	root.add_theme_constant_override("margin_top", 12)
	root.add_theme_constant_override("margin_bottom", 12)
	add_child(root)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	root.add_child(columns)

	columns.add_child(_build_left_panel())
	columns.add_child(_build_generators_panel())
	columns.add_child(_build_upgrades_panel())

	_float_container = Control.new()
	_float_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_float_container)

func _styled_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.086, 0.106, 0.176, 0.9)
	sb.border_color = Color(0.2, 0.28, 0.42)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	return panel

func _title(text: String, color: Color, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _build_left_panel() -> Control:
	var panel := _styled_panel()
	panel.custom_minimum_size = Vector2(360, 0)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	box.add_child(_title("STELLAR FORGE", ACCENT, 30))
	box.add_child(_title("Space Mining Colony", DIM, 14))
	box.add_child(_hsep())

	_ore_label = _title("0 Ore", GOLD, 34)
	box.add_child(_ore_label)
	_rate_label = _title("0 Ore/sec", OK, 16)
	box.add_child(_rate_label)

	box.add_child(_hsep())

	_mine_button = Button.new()
	_mine_button.text = "⛏  MINE ORE"
	_mine_button.custom_minimum_size = Vector2(0, 96)
	_mine_button.add_theme_font_size_override("font_size", 26)
	_mine_button.pressed.connect(_on_mine_pressed)
	box.add_child(_mine_button)

	_click_power_label = _title("+1 per click", DIM, 14)
	_click_power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_click_power_label)

	box.add_child(_hsep())

	box.add_child(_title("COLONY STATS", ACCENT, 16))
	_clicks_label = _stat_label()
	box.add_child(_clicks_label)
	_time_label = _stat_label()
	box.add_child(_time_label)
	_shard_label = _stat_label()
	box.add_child(_shard_label)
	_offline_label = _stat_label()
	_offline_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_offline_label)

	box.add_child(_hsep())

	box.add_child(_title("RELOCATE COLONY", GOLD, 16))
	_prestige_info = _stat_label()
	_prestige_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_prestige_info)
	_prestige_button = Button.new()
	_prestige_button.text = "Relocate for Star Shards"
	_prestige_button.pressed.connect(_on_prestige_pressed)
	box.add_child(_prestige_button)

	box.add_child(_hsep())

	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 8)
	var save_btn := Button.new()
	save_btn.text = "Save"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.pressed.connect(func(): Game.save_game())
	var wipe_btn := Button.new()
	wipe_btn.text = "Reset Save"
	wipe_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wipe_btn.pressed.connect(_confirm_wipe)
	save_row.add_child(save_btn)
	save_row.add_child(wipe_btn)
	box.add_child(save_row)

	return panel

func _stat_label() -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", DIM)
	return l

func _hsep() -> HSeparator:
	return HSeparator.new()

func _build_generators_panel() -> Control:
	var panel := _styled_panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	box.add_child(_title("GENERATORS", ACCENT, 20))
	box.add_child(_title("Automated miners produce Ore every second.", DIM, 12))
	box.add_child(_hsep())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	for i in range(Game.GENERATOR_DEFS.size()):
		list.add_child(_build_generator_row(i))

	return panel

func _build_generator_row(index: int) -> Control:
	var def = Game.GENERATOR_DEFS[index]
	var row_panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.14, 0.22)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	row_panel.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	row_panel.add_child(hb)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(info)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	var name_l := _title(def.name, Color.WHITE, 16)
	name_row.add_child(name_l)
	var count_l := _title("x0", GOLD, 16)
	name_row.add_child(count_l)
	info.add_child(name_row)

	var desc_l := _title(def.desc, DIM, 12)
	info.add_child(desc_l)
	var output_l := _title("", OK, 12)
	info.add_child(output_l)

	var buy_btn := Button.new()
	buy_btn.custom_minimum_size = Vector2(150, 0)
	buy_btn.pressed.connect(_on_buy_generator.bind(index))
	hb.add_child(buy_btn)

	_gen_rows.append({"count": count_l, "output": output_l, "button": buy_btn})
	return row_panel

func _build_upgrades_panel() -> Control:
	var panel := _styled_panel()
	panel.custom_minimum_size = Vector2(320, 0)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	box.add_child(_title("UPGRADES", ACCENT, 20))
	box.add_child(_title("One-time boosts. Appear when unlocked.", DIM, 12))
	box.add_child(_hsep())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	for i in range(Game.UPGRADE_DEFS.size()):
		list.add_child(_build_upgrade_row(i))

	return panel

func _build_upgrade_row(index: int) -> Control:
	var def = Game.UPGRADE_DEFS[index]
	var row_panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.14, 0.22)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	row_panel.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	row_panel.add_child(vb)

	vb.add_child(_title(def.name, GOLD, 15))
	vb.add_child(_title(def.desc, DIM, 12))

	var buy_btn := Button.new()
	buy_btn.pressed.connect(_on_buy_upgrade.bind(index))
	vb.add_child(buy_btn)

	_up_rows.append({"panel": row_panel, "button": buy_btn})
	return row_panel

# --- Actions -----------------------------------------------------------------
func _on_mine_pressed() -> void:
	var power := Game.click_power()
	Game.do_click()
	_spawn_float_text("+%s" % Game.fmt(power))

func _on_buy_generator(index: int) -> void:
	Game.buy_generator(index)

func _on_buy_upgrade(index: int) -> void:
	Game.buy_upgrade(index)

func _on_prestige_pressed() -> void:
	if not Game.can_prestige():
		return
	Game.prestige()

func _on_prestiged(shards_gained: int) -> void:
	_spawn_float_text("+%d Star Shards!" % shards_gained, GOLD)

func _confirm_wipe() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = "Reset ALL progress, including Star Shards? This cannot be undone."
	dialog.title = "Reset Save"
	add_child(dialog)
	dialog.confirmed.connect(func():
		Game.wipe_save()
		dialog.queue_free())
	dialog.canceled.connect(func(): dialog.queue_free())
	dialog.popup_centered()

# --- Refresh -----------------------------------------------------------------
func _process(_delta: float) -> void:
	_refresh()

func _refresh() -> void:
	_ore_label.text = "%s Ore" % Game.fmt(Game.ore)
	_rate_label.text = "%s Ore/sec" % Game.fmt(Game.ore_per_second())
	_click_power_label.text = "+%s per click" % Game.fmt(Game.click_power())

	_clicks_label.text = "Manual clicks: %d" % Game.manual_clicks
	_time_label.text = "Play time: %s" % Game.fmt_time(Game.play_time)
	_shard_label.text = "Star Shards: %d  (+%d%% production)" % [Game.star_shards, int(round(Game.star_shards * Game.SHARD_BONUS * 100.0))]

	if Game.last_offline_earned > 0.0:
		_offline_label.text = "Welcome back! Earned %s Ore while away (%s)." % [Game.fmt(Game.last_offline_earned), Game.fmt_time(Game.last_offline_seconds)]
		_offline_label.add_theme_color_override("font_color", OK)
	else:
		_offline_label.text = ""

	_refresh_prestige()
	_refresh_generators()
	_refresh_upgrades()

func _refresh_prestige() -> void:
	var pending := Game.pending_shards()
	if pending <= 0:
		_prestige_info.text = "Reach %s lifetime Ore this run to earn Star Shards. Each shard permanently boosts all production by %d%%." % [Game.fmt(Game.PRESTIGE_BASE), int(Game.SHARD_BONUS * 100.0)]
		_prestige_button.disabled = true
		_prestige_button.text = "Relocate (needs more Ore)"
	else:
		_prestige_info.text = "Relocating resets Ore, generators & upgrades but grants %d Star Shards (kept forever)." % pending
		_prestige_button.disabled = false
		_prestige_button.text = "Relocate for %d Star Shards" % pending

func _refresh_generators() -> void:
	for i in range(_gen_rows.size()):
		var r = _gen_rows[i]
		var count: int = Game.generators[i].count
		r.count.text = "x%d" % count
		r.output.text = "Each: %s/s   Total: %s/s" % [Game.fmt(Game.generator_rate(i)), Game.fmt(Game.generator_output(i))]
		var cost := Game.generator_cost(i)
		var affordable := Game.ore >= cost
		r.button.text = "Buy\n%s Ore" % Game.fmt(cost)
		r.button.disabled = not affordable

func _refresh_upgrades() -> void:
	for i in range(_up_rows.size()):
		var r = _up_rows[i]
		var bought: bool = Game.upgrades[i].bought
		var cost := float(Game.UPGRADE_DEFS[i].cost)
		if bought:
			r.panel.visible = true
			r.button.text = "OWNED"
			r.button.disabled = true
		elif Game.upgrade_unlocked(i):
			r.panel.visible = true
			r.button.text = "Buy — %s Ore" % Game.fmt(cost)
			r.button.disabled = Game.ore < cost
		else:
			r.panel.visible = false

# --- Floating click feedback -------------------------------------------------
func _spawn_float_text(text: String, color: Color = GOLD) -> void:
	if _mine_button == null:
		return
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var btn_center := _mine_button.global_position + _mine_button.size * 0.5
	l.global_position = btn_center + Vector2(randf_range(-40, 40), -10)
	_float_container.add_child(l)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(l, "global_position", l.global_position + Vector2(0, -70), 0.9)
	tween.tween_property(l, "modulate:a", 0.0, 0.9)
	tween.chain().tween_callback(l.queue_free)
