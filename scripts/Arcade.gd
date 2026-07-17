extends Control
## Colony Arcade - six real-time arcade minigames unlocked after the first
## Reincarnation. Each game is endless/high-score based: the further you get,
## the bigger the chest of Ore and/or Crystals you win. Rewards also scale with
## your overall progress (Game.arcade_power / arcade_ore_reward).

const ACCENT := Color(0.35, 0.78, 1.0)
const GOLD := Color(1.0, 0.82, 0.35)
const CRYSTAL := Color(0.72, 0.55, 1.0)
const OK := Color(0.45, 0.9, 0.55)
const BAD := Color(0.9, 0.45, 0.45)
const DIM := Color(0.6, 0.66, 0.78)

# "unit" = Ore units per point (fed to arcade_ore_reward); "crys_div" = points
# per Crystal earned. Bigger scores => bigger chests.
const GAMES := [
	{"id": "flyer",    "name": "Nebula Flyer",     "desc": "Flappy-style: flap a probe through asteroid gaps.",   "script": "res://scripts/games/NebulaFlyer.gd",     "how": "Click or SPACE to flap. Score = gaps passed.",        "unit": 0.7, "crys_div": 4},
	{"id": "crossing", "name": "Astro Crossing",   "desc": "Crossy-Road: hop across lanes of speeding shuttles.", "script": "res://scripts/games/AstroCrossing.gd",   "how": "Arrows / WASD. Reach the top strip to score.",        "unit": 0.9, "crys_div": 3},
	{"id": "serpent",  "name": "Cosmic Serpent",   "desc": "Snake: grow by collecting star cores.",              "script": "res://scripts/games/CosmicSerpent.gd",   "how": "Arrows / WASD to steer. Don't hit walls or self.",    "unit": 0.6, "crys_div": 4},
	{"id": "breaker",  "name": "Meteor Breaker",   "desc": "Breakout: smash meteor bricks, clear endless waves.", "script": "res://scripts/games/MeteorBreaker.gd",   "how": "Move the mouse to steer the paddle.",                 "unit": 0.5, "crys_div": 6},
	{"id": "blaster",  "name": "Asteroid Blaster", "desc": "Space-Invaders: blast the descending swarm.",        "script": "res://scripts/games/AsteroidBlaster.gd", "how": "← → move, SPACE to fire.",                            "unit": 0.5, "crys_div": 6},
	{"id": "runner",   "name": "Comet Runner",     "desc": "Endless runner: jump the crystal spikes.",           "script": "res://scripts/games/CometRunner.gd",     "how": "SPACE / click / UP to jump.",                         "unit": 0.6, "crys_div": 5},
]

var _grid: GridContainer
var _locked_panel: Control
var _modal: Control = null

func _ready() -> void:
	_build()
	Game.state_changed.connect(_refresh_lock)
	_refresh_lock()

func _build() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	box.add_child(_lbl("COLONY ARCADE", ACCENT, 20))
	box.add_child(_lbl("Real arcade games — the further you get, the bigger the chest of Ore or Crystals. Rewards grow as you do.", DIM, 12))
	box.add_child(HSeparator.new())

	_locked_panel = _build_locked()
	box.add_child(_locked_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)
	for g in GAMES:
		_grid.add_child(_build_card(g))

func _build_locked() -> Control:
	var p := _panel()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	p.add_child(vb)
	vb.add_child(_lbl("🔒  Arcade locked", GOLD, 16))
	vb.add_child(_lbl("Reincarnate at least once to open the Colony Arcade.", DIM, 13))
	return p

func _build_card(g: Dictionary) -> Control:
	var p := _panel()
	p.custom_minimum_size = Vector2(0, 132)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	p.add_child(vb)
	vb.add_child(_lbl(g.name, ACCENT, 16))
	var d := _lbl(g.desc, DIM, 12)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(d)
	var play := Button.new()
	play.text = "PLAY"
	play.pressed.connect(func(): _open_game(g))
	vb.add_child(play)
	return p

func _refresh_lock() -> void:
	var unlocked := Game.arcade_unlocked()
	_locked_panel.visible = not unlocked
	_grid.get_parent().visible = unlocked

# --- Modal plumbing ----------------------------------------------------------
func _open_overlay(title: String, min_size := Vector2(560, 500)) -> VBoxContainer:
	_close_modal()
	var dim := Control.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)

	var panel := _panel()
	panel.custom_minimum_size = min_size
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	var head := HBoxContainer.new()
	var t := _lbl(title, GOLD, 18)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := Button.new()
	close.text = "✕"
	close.pressed.connect(_close_modal)
	head.add_child(close)
	vb.add_child(head)
	vb.add_child(HSeparator.new())

	# Add to the scene root so the modal covers the whole window (not just the
	# Arcade tab), and is freed automatically on scene change.
	var host: Node = get_tree().current_scene
	if host == null:
		host = self
	host.add_child(dim)
	_modal = dim
	return vb

func _close_modal() -> void:
	if _modal != null and is_instance_valid(_modal):
		_modal.queue_free()
	_modal = null

# --- Launching a game --------------------------------------------------------
func _open_game(g: Dictionary) -> void:
	var vb := _open_overlay(g.name)
	vb.add_child(_lbl(g.how, DIM, 13))

	var game: Control = load(g.script).new()
	var holder := CenterContainer.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(game)
	vb.add_child(holder)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 10)
	vb.add_child(controls)
	var start := Button.new()
	start.text = "Start"
	start.custom_minimum_size = Vector2(120, 0)
	controls.add_child(start)
	var status := _lbl("Press Start to play.", DIM, 13)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(status)

	start.pressed.connect(func():
		start.text = "Restart"
		status.text = "Playing…"
		status.add_theme_color_override("font_color", OK)
		game.start())
	game.finished.connect(func(sc): _on_game_finished(g, sc, status))

func _on_game_finished(g: Dictionary, sc: int, status: Label) -> void:
	if is_instance_valid(status):
		status.text = "Run over — score %d" % sc
		status.add_theme_color_override("font_color", GOLD)
	var ore := Game.arcade_ore_reward(g.unit * float(sc)) if sc > 0 else 0.0
	var crys := int(float(sc) / float(g.crys_div))
	_show_chest(g.name, sc, ore, crys)

# --- Rewards -----------------------------------------------------------------
func _show_chest(game_name: String, sc: int, ore: float, crys: int) -> void:
	var vb := _open_overlay("🎁  Chest Recovered!", Vector2(380, 260))
	vb.add_child(_lbl("%s — score %d" % [game_name, sc], DIM, 13))
	if ore > 0.0:
		vb.add_child(_lbl("+ %s Ore" % Game.fmt(ore), GOLD, 22))
	if crys > 0:
		vb.add_child(_lbl("+ %d Crystal%s" % [crys, "" if crys == 1 else "s"], CRYSTAL, 22))
	if ore <= 0.0 and crys <= 0:
		vb.add_child(_lbl("…dust. Get further next run for a real chest!", DIM, 15))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	var claim := Button.new()
	claim.text = "Claim"
	claim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	claim.pressed.connect(func():
		if ore > 0.0: Game.grant_ore(ore)
		if crys > 0: Game.grant_crystals(crys)
		_close_modal())
	row.add_child(claim)

# --- helpers -----------------------------------------------------------------
func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.086, 0.106, 0.176, 0.98)
	sb.border_color = Color(0.24, 0.32, 0.48)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", sb)
	return p

func _lbl(text: String, color: Color, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
