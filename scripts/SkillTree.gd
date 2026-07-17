extends Control
## Radial "talent tree" view of the Crystal skill tree, with a live stats
## readout on the right (space-themed take on the reference art). Node buttons
## are placed radially around a central hub; edges are drawn by SkillTreeCanvas.

const CRYSTAL := Color(0.72, 0.55, 1.0)
const ACCENT := Color(0.35, 0.78, 1.0)
const GOLD := Color(1.0, 0.82, 0.35)
const OK := Color(0.45, 0.9, 0.55)
const DIM := Color(0.6, 0.66, 0.78)
const LOCKED := Color(0.32, 0.36, 0.46)

const NODE_SIZE := 34.0

var _canvas: Control
var _node_buttons: Dictionary = {}     # skill id -> Button
var _node_pos: Dictionary = {}         # skill id -> Vector2 (canvas-local center)
var _selected := ""

# Detail panel widgets.
var _d_name: Label
var _d_branch: Label
var _d_desc: Label
var _d_effect: Label
var _d_next: Label
var _d_button: Button

# Stats readout: key -> Label.
var _stats: Dictionary = {}

func _ready() -> void:
	_build()
	if not _selected and Game.SKILL_DEFS.size() > 0:
		_select(Game.SKILL_DEFS[0].id)
	Game.state_changed.connect(_refresh)
	_refresh()

func _build() -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 12)
	add_child(hb)

	# Left: radial canvas with node buttons.
	_canvas = load("res://scripts/SkillTreeCanvas.gd").new()
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.clip_contents = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.13, 0.6)
	sb.set_corner_radius_all(8)
	sb.border_color = Color(0.18, 0.24, 0.38)
	sb.set_border_width_all(1)
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", sb)
	frame.add_child(_canvas)
	hb.add_child(frame)

	for def in Game.SKILL_DEFS:
		_make_node(def)
	_canvas.resized.connect(_layout_nodes)
	call_deferred("_layout_nodes")

	# Right: detail + stats.
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(272, 0)
	right.add_theme_constant_override("separation", 10)
	hb.add_child(right)
	right.add_child(_build_detail_panel())
	var stats_scroll := ScrollContainer.new()
	stats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stats_scroll.add_child(_build_stats_panel())
	right.add_child(stats_scroll)

func _make_node(def: Dictionary) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(NODE_SIZE, NODE_SIZE)
	b.size = Vector2(NODE_SIZE, NODE_SIZE)
	b.add_theme_font_size_override("font_size", 13)
	b.tooltip_text = def.name
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): _select(def.id))
	b.mouse_entered.connect(func(): _select(def.id))
	_canvas.add_child(b)
	_node_buttons[def.id] = b

func _layout_nodes() -> void:
	if _canvas == null or _canvas.size == Vector2.ZERO:
		return
	var center := _canvas.size * 0.5
	var ring_spacing: float = min(_canvas.size.x, _canvas.size.y) * 0.5 * 0.92 / 4.4
	for def in Game.SKILL_DEFS:
		var rad := deg_to_rad(float(def.ang))
		var pos := center + Vector2(cos(rad), sin(rad)) * (float(def.ring) * ring_spacing)
		_node_pos[def.id] = pos
		var b: Button = _node_buttons[def.id]
		b.position = pos - b.size * 0.5
	_canvas.hub_pos = center
	_rebuild_edges()

func _rebuild_edges() -> void:
	var edges: Array = []
	for def in Game.SKILL_DEFS:
		if not _node_pos.has(def.id):
			continue
		for req_id in def.req.keys():
			if not _node_pos.has(req_id):
				continue
			var owned := Game.skill_level(def.id) > 0 and Game.skill_level(req_id) > 0
			var reachable := Game.skill_unlocked(def.id) or Game.skill_level(def.id) > 0
			var col := LOCKED
			var w := 2.0
			if owned:
				col = GOLD
				w = 3.0
			elif reachable:
				col = ACCENT.darkened(0.1)
				w = 2.5
			edges.append({"from": _node_pos[req_id], "to": _node_pos[def.id], "color": Color(col, 0.85), "width": w})
	# Faint spokes from the hub to each ring-1 node.
	for def in Game.SKILL_DEFS:
		if int(def.ring) == 1 and _node_pos.has(def.id):
			edges.append({"from": _canvas.hub_pos, "to": _node_pos[def.id], "color": Color(0.3, 0.4, 0.6, 0.5), "width": 1.5})
	_canvas.edges = edges
	_canvas.queue_redraw()

func _build_detail_panel() -> Control:
	var panel := _panel()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	_d_name = _lbl("", CRYSTAL, 17)
	box.add_child(_d_name)
	_d_branch = _lbl("", DIM, 11)
	box.add_child(_d_branch)
	_d_desc = _lbl("", Color.WHITE, 12)
	_d_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_d_desc)
	_d_effect = _lbl("", OK, 12)
	_d_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_d_effect)
	_d_next = _lbl("", GOLD, 12)
	_d_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_d_next)
	_d_button = Button.new()
	_d_button.pressed.connect(_on_learn)
	box.add_child(_d_button)
	return panel

func _build_stats_panel() -> Control:
	var panel := _panel()
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)

	_add_header(box, "COLONY", ACCENT)
	_add_stat(box, "shards", "Star Shards")
	_add_stat(box, "crystals", "Crystals")
	_add_stat(box, "reinc", "Reincarnations")

	_add_header(box, "PRODUCTION", ACCENT)
	_add_stat(box, "ops", "Ore / sec")
	_add_stat(box, "click", "Click power")
	_add_stat(box, "globalmult", "Global multiplier")
	_add_stat(box, "shardbonus", "Per-shard bonus")

	_add_header(box, "SKILL BONUSES", CRYSTAL)
	_add_stat(box, "b_prod", "Production")
	_add_stat(box, "b_click", "Click power")
	_add_stat(box, "b_shard", "Star Shard gain")
	_add_stat(box, "b_cost", "Generator discount")
	_add_stat(box, "b_off", "Offline earnings")
	_add_stat(box, "b_crys", "Crystal gain")

	_add_header(box, "PRESTIGE", GOLD)
	_add_stat(box, "pend_shard", "Pending Shards")
	_add_stat(box, "life_shard", "Shards this life")
	_add_stat(box, "pend_crys", "Pending Crystals")

	_add_header(box, "MASTERY", OK)
	_add_stat(box, "learned", "Skill levels")
	_add_stat(box, "time", "Play time")
	return panel

func _add_header(box: VBoxContainer, text: String, color: Color) -> void:
	var sep := HSeparator.new()
	box.add_child(sep)
	box.add_child(_lbl(text, color, 14))

func _add_stat(box: VBoxContainer, key: String, title: String) -> void:
	var row := HBoxContainer.new()
	var t := _lbl(title, DIM, 12)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	var v := _lbl("-", Color.WHITE, 12)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	box.add_child(row)
	_stats[key] = v

# --- interaction -------------------------------------------------------------
func _select(id: String) -> void:
	_selected = id
	_refresh_detail()

func _on_learn() -> void:
	if _selected != "":
		Game.buy_skill(_selected)

# --- refresh -----------------------------------------------------------------
func _refresh() -> void:
	_refresh_nodes()
	_refresh_detail()
	_refresh_stats()

func _refresh_nodes() -> void:
	for def in Game.SKILL_DEFS:
		var b: Button = _node_buttons[def.id]
		var lvl := Game.skill_level(def.id)
		var maxl := int(def.max)
		b.text = str(lvl) if lvl > 0 else ""
		var border := LOCKED
		var fill := Color(0.10, 0.13, 0.20)
		if lvl >= maxl and lvl > 0:
			border = OK
			fill = Color(0.16, 0.30, 0.20)
		elif lvl > 0:
			border = GOLD
			fill = Color(0.26, 0.22, 0.10)
		elif Game.skill_unlocked(def.id):
			border = ACCENT
			fill = Color(0.10, 0.16, 0.26)
			if def.id == _selected:
				fill = Color(0.14, 0.22, 0.34)
		_style_node(b, border, fill, def.id == _selected)
	_rebuild_edges()

func _style_node(b: Button, border: Color, fill: Color, selected: bool) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill if state != "hover" else fill.lightened(0.12)
		sb.set_corner_radius_all(int(NODE_SIZE / 2.0))
		sb.border_color = border.lightened(0.2) if selected else border
		sb.set_border_width_all(3 if selected else 2)
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_color", Color.WHITE)

func _refresh_detail() -> void:
	if _selected == "" or not _node_buttons.has(_selected):
		return
	var def := Game._skill_def(_selected)
	var lvl := Game.skill_level(_selected)
	var maxl := int(def.max)
	_d_name.text = def.name
	_d_branch.text = "%s spoke  ·  Lv %d/%d" % [def.branch, lvl, maxl]
	_d_desc.text = def.desc + " (per level)"
	var per := float(def.per_level) * 100.0
	_d_effect.text = "Current: +%s%%   ·   each level +%s%%" % [_num(per * lvl), _num(per)]

	if not Game.skill_unlocked(_selected):
		_d_next.text = "Locked — requires " + _req_text(def.req)
		_d_next.add_theme_color_override("font_color", LOCKED)
		_d_button.text = "LOCKED"
		_d_button.disabled = true
	elif lvl >= maxl:
		_d_next.text = "Fully mastered."
		_d_next.add_theme_color_override("font_color", OK)
		_d_button.text = "MAXED"
		_d_button.disabled = true
	else:
		var cost := Game.skill_cost(_selected)
		_d_next.text = "Next level: %d Crystal%s (you have %d)" % [cost, "" if cost == 1 else "s", Game.crystals]
		_d_next.add_theme_color_override("font_color", GOLD)
		_d_button.text = "Learn (%d Crystal%s)" % [cost, "" if cost == 1 else "s"]
		_d_button.disabled = Game.crystals < cost

func _refresh_stats() -> void:
	_stats["shards"].text = str(Game.star_shards)
	_stats["crystals"].text = str(Game.crystals)
	_stats["reinc"].text = str(Game.reincarnations)

	_stats["ops"].text = Game.fmt(Game.ore_per_second()) + "/s"
	_stats["click"].text = "+" + Game.fmt(Game.click_power())
	_stats["globalmult"].text = "x%.2f" % Game.global_multiplier()
	_stats["shardbonus"].text = "+%s%%" % _num(Game.shard_bonus_each() * 100.0)

	_stats["b_prod"].text = "+%s%%" % _num(Game.skill_effect("prod_mult") * 100.0)
	_stats["b_click"].text = "+%s%%" % _num(Game.skill_effect("click_mult") * 100.0)
	_stats["b_shard"].text = "+%s%%" % _num(Game.skill_effect("shard_mult") * 100.0)
	_stats["b_cost"].text = "%s%%" % _num(Game.cost_discount() * 100.0)
	_stats["b_off"].text = "+%s%%" % _num(Game.skill_effect("offline") * 100.0)
	_stats["b_crys"].text = "+%s%%" % _num(Game.skill_effect("crystal_mult") * 100.0)

	_stats["pend_shard"].text = str(Game.pending_shards())
	_stats["life_shard"].text = str(Game.shards_this_reincarnation)
	_stats["pend_crys"].text = str(Game.pending_crystals())

	var levels := 0
	var maxlevels := 0
	for def in Game.SKILL_DEFS:
		levels += Game.skill_level(def.id)
		maxlevels += int(def.max)
	_stats["learned"].text = "%d / %d" % [levels, maxlevels]
	_stats["time"].text = Game.fmt_time(Game.play_time)

# --- helpers -----------------------------------------------------------------
func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.086, 0.106, 0.176, 0.95)
	sb.border_color = Color(0.2, 0.28, 0.42)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	return p

func _lbl(text: String, color: Color, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _req_text(req: Dictionary) -> String:
	var parts: Array = []
	for id in req.keys():
		parts.append("%s Lv%d" % [Game._skill_def(id).name, int(req[id])])
	return ", ".join(parts)

func _num(v: float) -> String:
	if abs(v - round(v)) < 0.05:
		return "%d" % int(round(v))
	return "%.1f" % v
