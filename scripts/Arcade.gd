extends Control
## Colony Arcade - six replayable minigames unlocked after the first
## Reincarnation. Each win drops a small chest of Ore and/or Crystals whose
## size scales with your overall progress (Game.arcade_power / arcade_ore_reward).

const ACCENT := Color(0.35, 0.78, 1.0)
const GOLD := Color(1.0, 0.82, 0.35)
const CRYSTAL := Color(0.72, 0.55, 1.0)
const OK := Color(0.45, 0.9, 0.55)
const BAD := Color(0.9, 0.45, 0.45)
const DIM := Color(0.6, 0.66, 0.78)

const GAMES := [
	{"id": "reaction", "name": "Reaction Core",  "desc": "Hit the core the instant it goes green.",         "base": 1.2},
	{"id": "sequence", "name": "Sequence Lock",  "desc": "Repeat the flashing star sequence.",              "base": 1.8},
	{"id": "slots",    "name": "Cosmic Slots",   "desc": "Spin the reels — match symbols for Crystals.",    "base": 1.0},
	{"id": "meteor",   "name": "Meteor Sweep",   "desc": "Tap meteors before the timer runs out.",          "base": 1.5},
	{"id": "code",     "name": "Airlock Code",   "desc": "Crack the code with higher / lower hints.",       "base": 2.0},
	{"id": "warp",     "name": "Warp Math",      "desc": "Solve the nav equation before warp.",             "base": 1.3},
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
	box.add_child(_lbl("Play as often as you like — every win drops a chest of Ore or Crystals. Rewards grow as you do.", DIM, 12))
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
	p.custom_minimum_size = Vector2(0, 128)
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
	play.pressed.connect(func(): _open_game(g.id))
	vb.add_child(play)
	return p

func _refresh_lock() -> void:
	var unlocked := Game.arcade_unlocked()
	_locked_panel.visible = not unlocked
	_grid.get_parent().visible = unlocked

# --- Modal plumbing ----------------------------------------------------------
func _open_overlay(title: String, min_size := Vector2(440, 320)) -> VBoxContainer:
	_close_modal()
	var dim := Control.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(bg)

	var panel := _panel()
	panel.custom_minimum_size = min_size
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dim.add_child(panel)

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

	add_child(dim)
	_modal = dim
	return vb

func _close_modal() -> void:
	if _modal != null and is_instance_valid(_modal):
		_modal.queue_free()
	_modal = null

func _open_game(id: String) -> void:
	match id:
		"reaction": _game_reaction()
		"sequence": _game_sequence()
		"slots": _game_slots()
		"meteor": _game_meteor()
		"code": _game_code()
		"warp": _game_warp()

# --- Rewards -----------------------------------------------------------------
func _crystal_ceiling() -> int:
	return int(max(2, round(1.0 + Game.reincarnations * 0.6 + Game.star_shards * 0.05)))

func _win(base_units: float, crystal_chance: float, crystal_scale := 1.0) -> void:
	var ore := Game.arcade_ore_reward(base_units)
	var crys := 0
	if randf() < crystal_chance:
		crys = int(ceil((1 + randi() % _crystal_ceiling()) * crystal_scale))
	_show_chest(ore, crys)

func _show_chest(ore: float, crys: int) -> void:
	var vb := _open_overlay("🎁  Chest Recovered!", Vector2(360, 220))
	vb.add_child(_lbl("You won:", DIM, 13))
	if ore > 0.0:
		vb.add_child(_lbl("+ %s Ore" % Game.fmt(ore), GOLD, 20))
	if crys > 0:
		vb.add_child(_lbl("+ %d Crystal%s" % [crys, "" if crys == 1 else "s"], CRYSTAL, 20))
	if ore <= 0.0 and crys <= 0:
		vb.add_child(_lbl("...dust. Better luck next time!", DIM, 16))
	var claim := Button.new()
	claim.text = "Claim"
	claim.pressed.connect(func():
		if ore > 0.0: Game.grant_ore(ore)
		if crys > 0: Game.grant_crystals(crys)
		_close_modal())
	vb.add_child(claim)

func _lose(msg: String) -> void:
	var vb := _open_overlay("Missed!", Vector2(340, 180))
	vb.add_child(_lbl(msg, BAD, 15))
	var again := Button.new()
	again.text = "Close"
	again.pressed.connect(_close_modal)
	vb.add_child(again)

# --- Game 1: Reaction Core ---------------------------------------------------
func _game_reaction() -> void:
	var vb := _open_overlay("Reaction Core")
	vb.add_child(_lbl("Wait for GREEN, then hit the core. Don't jump early!", DIM, 13))
	var core := Button.new()
	core.custom_minimum_size = Vector2(0, 160)
	core.text = "WAIT..."
	core.add_theme_font_size_override("font_size", 28)
	_set_btn_color(core, Color(0.5, 0.2, 0.2))
	vb.add_child(core)

	var state := {"armed": false, "done": false, "green_at": 0.0}
	var arm_timer := get_tree().create_timer(randf_range(1.2, 3.0))
	arm_timer.timeout.connect(func():
		if state.done or not is_instance_valid(core):
			return
		state.armed = true
		state.green_at = Time.get_ticks_msec()
		core.text = "CLICK!"
		_set_btn_color(core, Color(0.2, 0.55, 0.25)))
	core.pressed.connect(func():
		if state.done:
			return
		if not state.armed:
			state.done = true
			_lose("Too early! You jumped the gun.")
		else:
			state.done = true
			var dt: int = Time.get_ticks_msec() - int(state.green_at)
			if dt <= 700:
				_win(GAMES[0].base, 0.4)
			else:
				_lose("Too slow (%d ms)." % dt))

# --- Game 2: Sequence Lock ---------------------------------------------------
func _game_sequence() -> void:
	var vb := _open_overlay("Sequence Lock")
	var info := _lbl("Watch the sequence, then repeat it.", DIM, 13)
	vb.add_child(info)
	var colors := [Color(0.9,0.4,0.4), Color(0.4,0.8,0.5), Color(0.45,0.6,1.0), Color(1.0,0.82,0.35)]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	var pads: Array = []
	for i in range(4):
		var b := Button.new()
		b.custom_minimum_size = Vector2(120, 80)
		_set_btn_color(b, colors[i].darkened(0.35))
		grid.add_child(b)
		pads.append(b)

	var length: int = 3 + min(Game.reincarnations, 4)
	var seq: Array = []
	for i in range(length):
		seq.append(randi() % 4)

	var st := {"input": [], "accepting": false}
	# Flash the sequence.
	_flash_sequence(pads, colors, seq, 0, info, st)

	for i in range(4):
		var idx := i
		pads[i].pressed.connect(func():
			if not st.accepting:
				return
			_pulse(pads[idx], colors[idx])
			st.input.append(idx)
			var n: int = st.input.size() - 1
			if st.input[n] != seq[n]:
				st.accepting = false
				_lose("Wrong sequence!")
				return
			if st.input.size() == seq.size():
				st.accepting = false
				_win(GAMES[1].base, 0.6, 1.5))

func _flash_sequence(pads: Array, colors: Array, seq: Array, i: int, info: Label, st: Dictionary) -> void:
	if not is_instance_valid(info):
		return
	if i >= seq.size():
		info.text = "Your turn — repeat it!"
		info.add_theme_color_override("font_color", OK)
		st.accepting = true
		return
	info.text = "Watch... %d / %d" % [i + 1, seq.size()]
	_pulse(pads[seq[i]], colors[seq[i]])
	get_tree().create_timer(0.6).timeout.connect(func(): _flash_sequence(pads, colors, seq, i + 1, info, st))

func _pulse(b: Button, c: Color) -> void:
	if not is_instance_valid(b):
		return
	_set_btn_color(b, c)
	get_tree().create_timer(0.3).timeout.connect(func():
		if is_instance_valid(b): _set_btn_color(b, c.darkened(0.35)))

# --- Game 3: Cosmic Slots ----------------------------------------------------
func _game_slots() -> void:
	var vb := _open_overlay("Cosmic Slots")
	vb.add_child(_lbl("Match 2 for Ore, match all 3 for a Crystal jackpot!", DIM, 13))
	var symbols := ["★", "☄", "🪐", "🛰", "☀"]
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)
	var reels: Array = []
	for i in range(3):
		var l := _lbl("?", GOLD, 48)
		l.custom_minimum_size = Vector2(80, 90)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(l)
		reels.append(l)
	var spin := Button.new()
	spin.text = "SPIN"
	vb.add_child(spin)
	var st := {"spinning": false}
	spin.pressed.connect(func():
		if st.spinning:
			return
		st.spinning = true
		spin.disabled = true
		_spin_reels(reels, symbols, 0, st))

func _spin_reels(reels: Array, symbols: Array, ticks: int, st: Dictionary) -> void:
	if not is_instance_valid(reels[0]):
		return
	for r in reels:
		r.text = symbols[randi() % symbols.size()]
	if ticks < 12:
		get_tree().create_timer(0.08 + ticks * 0.02).timeout.connect(func(): _spin_reels(reels, symbols, ticks + 1, st))
		return
	var a: String = reels[0].text
	var b: String = reels[1].text
	var c: String = reels[2].text
	if a == b and b == c:
		_win(GAMES[2].base * 3.0, 1.0, 2.0)
	elif a == b or b == c or a == c:
		_win(GAMES[2].base, 0.15)
	else:
		_lose("No match. Spin again!")

# --- Game 4: Meteor Sweep ----------------------------------------------------
func _game_meteor() -> void:
	var vb := _open_overlay("Meteor Sweep", Vector2(520, 460))
	var target: int = 6 + Game.reincarnations
	var info := _lbl("Tap meteors! Score %d in 8s." % target, DIM, 14)
	vb.add_child(info)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	vb.add_child(grid)
	var cells: Array = []
	for i in range(16):
		var b := Button.new()
		b.custom_minimum_size = Vector2(96, 70)
		b.text = ""
		_set_btn_color(b, Color(0.12, 0.15, 0.24))
		grid.add_child(b)
		cells.append(b)

	var st := {"score": 0, "time": 8.0, "active": -1, "over": false}
	for i in range(16):
		var idx := i
		cells[i].pressed.connect(func():
			if st.over or st.active != idx:
				return
			st.score += 1
			info.text = "Score: %d / %d   ·   %.1fs" % [st.score, target, st.time]
			cells[idx].text = ""
			_set_btn_color(cells[idx], Color(0.12, 0.15, 0.24))
			st.active = -1)
	_meteor_tick(cells, st, target, info)

func _meteor_tick(cells: Array, st: Dictionary, target: int, info: Label) -> void:
	if st.over or not is_instance_valid(info):
		return
	# Move meteor.
	if st.active >= 0:
		cells[st.active].text = ""
		_set_btn_color(cells[st.active], Color(0.12, 0.15, 0.24))
	var n := randi() % 16
	st.active = n
	cells[n].text = "☄"
	_set_btn_color(cells[n], Color(0.4, 0.25, 0.15))
	st.time -= 0.7
	info.text = "Score: %d / %d   ·   %.1fs" % [st.score, target, max(st.time, 0.0)]
	if st.time <= 0.0:
		st.over = true
		if st.score >= target:
			_win(GAMES[3].base * (1.0 + float(st.score - target) * 0.1), 0.45)
		else:
			_lose("Only %d/%d meteors." % [st.score, target])
		return
	get_tree().create_timer(0.7).timeout.connect(func(): _meteor_tick(cells, st, target, info))

# --- Game 5: Airlock Code ----------------------------------------------------
func _game_code() -> void:
	var vb := _open_overlay("Airlock Code")
	var secret := 1 + randi() % 50
	var guesses := 6
	var st := {"left": guesses}
	var info := _lbl("Guess 1-50. %d tries left." % guesses, DIM, 14)
	vb.add_child(info)
	var hint := _lbl("", GOLD, 16)
	vb.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var spin := SpinBox.new()
	spin.min_value = 1
	spin.max_value = 50
	spin.value = 25
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spin)
	var go := Button.new()
	go.text = "Try"
	row.add_child(go)
	vb.add_child(row)
	go.pressed.connect(func():
		var g := int(spin.value)
		if g == secret:
			hint.text = "Unlocked!"
			go.disabled = true
			_win(GAMES[4].base, 0.7, 1.5)
			return
		st.left -= 1
		hint.text = "Too low ↑" if g < secret else "Too high ↓"
		info.text = "%d tries left." % st.left
		if st.left <= 0:
			go.disabled = true
			_lose("Locked out! Code was %d." % secret))

# --- Game 6: Warp Math -------------------------------------------------------
func _game_warp() -> void:
	var vb := _open_overlay("Warp Math")
	var a: int = 2 + randi() % (8 + Game.reincarnations * 2)
	var b: int = 2 + randi() % (8 + Game.reincarnations * 2)
	var ops := ["+", "-", "×"]
	var op: String = ops[randi() % ops.size()]
	var answer := 0
	match op:
		"+": answer = a + b
		"-": answer = a - b
		"×": answer = a * b
	vb.add_child(_lbl("Solve before warp (5s):", DIM, 13))
	vb.add_child(_lbl("%d %s %d = ?" % [a, op, b], GOLD, 30))
	var timer_lbl := _lbl("5.0s", ACCENT, 14)
	vb.add_child(timer_lbl)

	var choices := [answer, answer + 1 + randi() % 5, answer - 1 - randi() % 5, answer + 3 + randi() % 7]
	choices.shuffle()
	var st := {"done": false, "time": 5.0}
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)
	for c in choices:
		var b2 := Button.new()
		b2.text = str(c)
		b2.custom_minimum_size = Vector2(120, 48)
		var val: int = c
		b2.pressed.connect(func():
			if st.done:
				return
			st.done = true
			if val == answer:
				_win(GAMES[5].base, 0.35)
			else:
				_lose("Wrong! Answer was %d." % answer))
		grid.add_child(b2)
	_warp_countdown(timer_lbl, st, answer)

func _warp_countdown(lbl: Label, st: Dictionary, answer: int) -> void:
	if st.done or not is_instance_valid(lbl):
		return
	st.time -= 0.1
	lbl.text = "%.1fs" % max(st.time, 0.0)
	if st.time <= 0.0:
		st.done = true
		_lose("Out of time! Answer was %d." % answer)
		return
	get_tree().create_timer(0.1).timeout.connect(func(): _warp_countdown(lbl, st, answer))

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

func _set_btn_color(b: Button, c: Color) -> void:
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c if state != "hover" else c.lightened(0.1)
		sb.set_corner_radius_all(6)
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_color", Color.WHITE)
