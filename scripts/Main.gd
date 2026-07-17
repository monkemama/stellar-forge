extends Control
## Stellar Forge - UI controller. Builds the entire interface in code and
## refreshes it from the Game singleton each frame.

const ACCENT := Color(0.35, 0.78, 1.0)
const GOLD := Color(1.0, 0.82, 0.35)
const CRYSTAL := Color(0.72, 0.55, 1.0)
const DIM := Color(0.6, 0.66, 0.78)
const OK := Color(0.45, 0.9, 0.55)
const BAD := Color(0.9, 0.45, 0.45)
const LOCKED := Color(0.4, 0.44, 0.55)

# Resource-bar chips: id -> value Label.
var _chips: Dictionary = {}

# Left panel refs.
var _mine_button: Button
var _click_power_label: Label
var _progress: ProgressBar
var _progress_label: Label

var _clicks_label: Label
var _time_label: Label
var _reinc_label: Label
var _offline_label: Label

var _prestige_button: Button
var _prestige_info: Label
var _reincarnate_button: Button
var _reincarnate_info: Label

var _gen_rows: Array = []       # {count, output, button}
var _up_rows: Array = []        # {panel, button}
var _skill_rows: Array = []     # {panel, level, effect, button, id}

var _float_container: Control

func _ready() -> void:
	_build_ui()
	Game.state_changed.connect(_refresh)
	Game.prestiged.connect(func(n): _spawn_float_text("+%d Star Shards!" % n, GOLD))
	Game.reincarnated.connect(func(n): _spawn_float_text("+%d Crystals!" % n, CRYSTAL))
	_refresh()

# --- UI construction ---------------------------------------------------------
func _build_ui() -> void:
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("margin_left", 14)
	root.add_theme_constant_override("margin_right", 14)
	root.add_theme_constant_override("margin_top", 12)
	root.add_theme_constant_override("margin_bottom", 12)
	add_child(root)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	root.add_child(outer)

	outer.add_child(_build_resource_bar())

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	outer.add_child(columns)

	columns.add_child(_build_left_panel())
	columns.add_child(_build_tabs())

	_float_container = Control.new()
	_float_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_float_container)

func _styled_panel(bg := Color(0.086, 0.106, 0.176, 0.92), border := Color(0.2, 0.28, 0.42)) -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	return panel

func _label(text: String, color: Color, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _hsep() -> HSeparator:
	return HSeparator.new()

# --- Resource bar (top HUD) --------------------------------------------------
func _build_resource_bar() -> Control:
	var panel := _styled_panel(Color(0.06, 0.08, 0.15, 0.95), Color(0.24, 0.34, 0.5))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var brand := VBoxContainer.new()
	brand.add_child(_label("STELLAR FORGE", ACCENT, 22))
	brand.add_child(_label("Space Mining Colony", DIM, 11))
	row.add_child(brand)

	row.add_child(_vsep())
	row.add_child(_make_chip("ore", "ORE", GOLD))
	row.add_child(_make_chip("rate", "ORE / SEC", OK))
	row.add_child(_vsep())
	row.add_child(_make_chip("shards", "STAR SHARDS", GOLD))
	row.add_child(_make_chip("crystals", "CRYSTALS", CRYSTAL))
	row.add_child(_make_chip("reinc", "REINCARNATIONS", CRYSTAL))
	return panel

func _vsep() -> VSeparator:
	return VSeparator.new()

func _make_chip(id: String, title: String, color: Color) -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	box.add_child(_label(title, DIM, 11))
	var val := _label("0", color, 22)
	box.add_child(val)
	_chips[id] = val
	return box

# --- Left panel --------------------------------------------------------------
func _build_left_panel() -> Control:
	var panel := _styled_panel()
	panel.custom_minimum_size = Vector2(340, 0)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	scroll.add_child(box)

	_mine_button = Button.new()
	_mine_button.text = "⛏  MINE ORE"
	_mine_button.custom_minimum_size = Vector2(0, 90)
	_mine_button.add_theme_font_size_override("font_size", 24)
	_mine_button.pressed.connect(_on_mine_pressed)
	box.add_child(_mine_button)

	_click_power_label = _label("+1 per click", DIM, 14)
	_click_power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_click_power_label)

	_progress_label = _label("", DIM, 11)
	box.add_child(_progress_label)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size = Vector2(0, 12)
	box.add_child(_progress)

	box.add_child(_hsep())

	# Layer 1 - Relocate Colony.
	box.add_child(_label("RELOCATE COLONY", GOLD, 15))
	_prestige_info = _label("", DIM, 12)
	_prestige_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_prestige_info)
	_prestige_button = Button.new()
	_prestige_button.pressed.connect(_on_prestige_pressed)
	box.add_child(_prestige_button)

	box.add_child(_hsep())

	# Layer 2 - Reincarnate.
	box.add_child(_label("REINCARNATE", CRYSTAL, 15))
	_reincarnate_info = _label("", DIM, 12)
	_reincarnate_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_reincarnate_info)
	_reincarnate_button = Button.new()
	_reincarnate_button.pressed.connect(_on_reincarnate_pressed)
	box.add_child(_reincarnate_button)

	box.add_child(_hsep())

	box.add_child(_label("COLONY STATS", ACCENT, 15))
	_clicks_label = _label("", DIM, 13)
	box.add_child(_clicks_label)
	_time_label = _label("", DIM, 13)
	box.add_child(_time_label)
	_reinc_label = _label("", DIM, 13)
	box.add_child(_reinc_label)
	_offline_label = _label("", OK, 13)
	_offline_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_offline_label)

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

# --- Tabbed right side -------------------------------------------------------
func _build_tabs() -> Control:
	var tabs := TabContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var gen := _build_generators_panel()
	gen.name = "Generators"
	tabs.add_child(gen)

	var up := _build_upgrades_panel()
	up.name = "Upgrades"
	tabs.add_child(up)

	var sk := _build_skilltree_panel()
	sk.name = "Skill Tree"
	tabs.add_child(sk)
	return tabs

func _scroll_list(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	return list

func _row_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.14, 0.22)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	return p

func _build_generators_panel() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(_label("Automated miners produce Ore every second.", DIM, 12))
	var list := _scroll_list(box)
	for i in range(Game.GENERATOR_DEFS.size()):
		list.add_child(_build_generator_row(i))
	return box

func _build_generator_row(index: int) -> Control:
	var def = Game.GENERATOR_DEFS[index]
	var p := _row_panel()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	p.add_child(hb)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(info)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	name_row.add_child(_label(def.name, Color.WHITE, 16))
	var count_l := _label("x0", GOLD, 16)
	name_row.add_child(count_l)
	info.add_child(name_row)
	info.add_child(_label(def.desc, DIM, 12))
	var output_l := _label("", OK, 12)
	info.add_child(output_l)

	var buy_btn := Button.new()
	buy_btn.custom_minimum_size = Vector2(150, 0)
	buy_btn.pressed.connect(func(): Game.buy_generator(index))
	hb.add_child(buy_btn)

	_gen_rows.append({"count": count_l, "output": output_l, "button": buy_btn})
	return p

func _build_upgrades_panel() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(_label("One-time boosts, bought with Ore. Appear when unlocked.", DIM, 12))
	var list := _scroll_list(box)
	for i in range(Game.UPGRADE_DEFS.size()):
		list.add_child(_build_upgrade_row(i))
	return box

func _build_upgrade_row(index: int) -> Control:
	var def = Game.UPGRADE_DEFS[index]
	var p := _row_panel()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	p.add_child(hb)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_label(def.name, GOLD, 15))
	info.add_child(_label(def.desc, DIM, 12))
	hb.add_child(info)

	var buy_btn := Button.new()
	buy_btn.custom_minimum_size = Vector2(150, 0)
	buy_btn.pressed.connect(func(): Game.buy_upgrade(index))
	hb.add_child(buy_btn)

	_up_rows.append({"panel": p, "button": buy_btn})
	return p

func _build_skilltree_panel() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(_label("Spend Crystals (earned by Reincarnating) on permanent skills.", CRYSTAL, 12))
	box.add_child(_label("Skills persist through Relocate and Reincarnate.", DIM, 11))
	var list := _scroll_list(box)
	for i in range(Game.SKILL_DEFS.size()):
		list.add_child(_build_skill_row(i))
	return box

func _build_skill_row(index: int) -> Control:
	var def = Game.SKILL_DEFS[index]
	var p := _row_panel()
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	p.add_child(hb)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	name_row.add_child(_label(def.name, CRYSTAL, 15))
	var level_l := _label("", GOLD, 14)
	name_row.add_child(level_l)
	info.add_child(name_row)
	info.add_child(_label(def.desc + " per level.", DIM, 12))
	var effect_l := _label("", OK, 12)
	effect_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(effect_l)
	hb.add_child(info)

	var buy_btn := Button.new()
	buy_btn.custom_minimum_size = Vector2(150, 0)
	buy_btn.pressed.connect(func(): Game.buy_skill(def.id))
	hb.add_child(buy_btn)

	_skill_rows.append({"panel": p, "level": level_l, "effect": effect_l, "button": buy_btn, "id": def.id, "index": index})
	return p

# --- Actions -----------------------------------------------------------------
func _on_mine_pressed() -> void:
	var power := Game.click_power()
	Game.do_click()
	_spawn_float_text("+%s" % Game.fmt(power))

func _on_prestige_pressed() -> void:
	if Game.can_prestige():
		Game.prestige()

func _on_reincarnate_pressed() -> void:
	if not Game.can_reincarnate():
		return
	var d := ConfirmationDialog.new()
	d.title = "Reincarnate"
	d.dialog_text = "Reincarnate now?\n\nThis resets Ore, generators, upgrades AND Star Shards, but grants %d Crystals to spend in the Skill Tree. Skills are kept forever." % Game.pending_crystals()
	add_child(d)
	d.confirmed.connect(func():
		Game.reincarnate()
		d.queue_free())
	d.canceled.connect(func(): d.queue_free())
	d.popup_centered()

func _confirm_wipe() -> void:
	var d := ConfirmationDialog.new()
	d.title = "Reset Save"
	d.dialog_text = "Reset ALL progress, including Crystals and skills? This cannot be undone."
	add_child(d)
	d.confirmed.connect(func():
		Game.wipe_save()
		d.queue_free())
	d.canceled.connect(func(): d.queue_free())
	d.popup_centered()

# --- Refresh -----------------------------------------------------------------
func _process(_delta: float) -> void:
	_refresh()

func _refresh() -> void:
	_chips["ore"].text = Game.fmt(Game.ore)
	_chips["rate"].text = Game.fmt(Game.ore_per_second())
	_chips["shards"].text = "%d" % Game.star_shards
	_chips["crystals"].text = "%d" % Game.crystals
	_chips["reinc"].text = "%d" % Game.reincarnations

	_click_power_label.text = "+%s per click" % Game.fmt(Game.click_power())

	_clicks_label.text = "Manual clicks: %d" % Game.manual_clicks
	_time_label.text = "Play time: %s" % Game.fmt_time(Game.play_time)
	_reinc_label.text = "Shards this life: %d   ·   Crystals earned: %d" % [Game.shards_this_reincarnation, Game.total_crystals_earned]

	if Game.last_offline_earned > 0.0:
		_offline_label.text = "Welcome back! Earned %s Ore while away (%s)." % [Game.fmt(Game.last_offline_earned), Game.fmt_time(Game.last_offline_seconds)]
	else:
		_offline_label.text = ""

	_refresh_progress()
	_refresh_prestige()
	_refresh_reincarnate()
	_refresh_generators()
	_refresh_upgrades()
	_refresh_skills()

func _refresh_progress() -> void:
	# Progress toward the next Star Shard this run.
	var per_shard := Game.PRESTIGE_BASE
	var have := Game.pending_shards()
	var next_threshold := pow(float(have + 1), 2.0) * per_shard
	var prev_threshold := pow(float(have), 2.0) * per_shard
	var span: float = max(next_threshold - prev_threshold, 1.0)
	var frac: float = clamp((Game.ore_this_prestige - prev_threshold) / span, 0.0, 1.0)
	_progress.value = frac * 100.0
	_progress_label.text = "Next Star Shard: %s / %s Ore this run" % [Game.fmt(Game.ore_this_prestige), Game.fmt(next_threshold)]

func _refresh_prestige() -> void:
	var pending := Game.pending_shards()
	if pending <= 0:
		_prestige_info.text = "Reach %s Ore this run to earn Star Shards (+%d%% production each)." % [Game.fmt(Game.PRESTIGE_BASE), int(Game.SHARD_BONUS * 100.0)]
		_prestige_button.disabled = true
		_prestige_button.text = "Relocate (needs more Ore)"
	else:
		_prestige_info.text = "Resets Ore, generators & upgrades for %d Star Shards (kept until Reincarnate)." % pending
		_prestige_button.disabled = false
		_prestige_button.text = "Relocate for %d Star Shards" % pending

func _refresh_reincarnate() -> void:
	var pending := Game.pending_crystals()
	if pending <= 0:
		_reincarnate_info.text = "Earn %d Star Shards this life to reincarnate for Crystals (you have %d)." % [Game.REINCARNATE_MIN_SHARDS, Game.shards_this_reincarnation]
		_reincarnate_button.disabled = true
		_reincarnate_button.text = "Reincarnate (needs Shards)"
	else:
		_reincarnate_info.text = "Deep reset (incl. Star Shards) for %d Crystals to spend in the Skill Tree." % pending
		_reincarnate_button.disabled = false
		_reincarnate_button.text = "Reincarnate for %d Crystals" % pending

func _refresh_generators() -> void:
	for i in range(_gen_rows.size()):
		var r = _gen_rows[i]
		r.count.text = "x%d" % Game.generators[i].count
		r.output.text = "Each: %s/s   Total: %s/s" % [Game.fmt(Game.generator_rate(i)), Game.fmt(Game.generator_output(i))]
		var cost := Game.generator_cost(i)
		r.button.text = "Buy\n%s Ore" % Game.fmt(cost)
		r.button.disabled = Game.ore < cost

func _refresh_upgrades() -> void:
	for i in range(_up_rows.size()):
		var r = _up_rows[i]
		var cost := float(Game.UPGRADE_DEFS[i].cost)
		if Game.upgrades[i].bought:
			r.panel.visible = true
			r.button.text = "OWNED"
			r.button.disabled = true
		elif Game.upgrade_unlocked(i):
			r.panel.visible = true
			r.button.text = "Buy\n%s Ore" % Game.fmt(cost)
			r.button.disabled = Game.ore < cost
		else:
			r.panel.visible = false

func _refresh_skills() -> void:
	for r in _skill_rows:
		var def = Game.SKILL_DEFS[r.index]
		var lvl := Game.skill_level(r.id)
		var maxl := int(def.max)
		r.level.text = "Lv %d/%d" % [lvl, maxl]

		var per := float(def.per_level) * 100.0
		var current := per * lvl
		r.effect.text = "Now: +%s%%   (each level +%s%%)" % [_trim(current), _trim(per)]

		if not Game.skill_unlocked(r.id):
			r.button.text = "LOCKED"
			r.button.disabled = true
			r.effect.text = "Requires: %s" % _req_text(def.req)
			r.effect.add_theme_color_override("font_color", LOCKED)
		elif Game.skill_at_max(r.id):
			r.button.text = "MAXED"
			r.button.disabled = true
			r.effect.add_theme_color_override("font_color", OK)
		else:
			var cost := Game.skill_cost(r.id)
			r.button.text = "Buy\n%d Crystal%s" % [cost, "" if cost == 1 else "s"]
			r.button.disabled = Game.crystals < cost
			r.effect.add_theme_color_override("font_color", OK)

func _req_text(req: Dictionary) -> String:
	var parts: Array = []
	for id in req.keys():
		parts.append("%s Lv%d" % [Game._skill_def(id).name, int(req[id])])
	return ", ".join(parts)

func _trim(v: float) -> String:
	if v == floor(v):
		return "%d" % int(v)
	return "%.1f" % v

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
