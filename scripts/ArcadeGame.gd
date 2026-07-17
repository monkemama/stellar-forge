extends Control
## Base class for the real-time Arcade minigames. Owns a fixed-size play field
## drawn with _draw, a small HUD label, and the run lifecycle. Subclasses
## override _on_start / _update / _render / _on_key and call `end_game()` when
## the run is over. Reward scales with `score`, so the further you get the more
## you win (the Arcade turns `score` into an Ore/Crystal chest).

signal finished(score: int)

const FIELD := Vector2(520, 380)

const BG := Color(0.055, 0.07, 0.13)
const ACCENT := Color(0.35, 0.78, 1.0)
const STAR := Color(0.8, 0.85, 1.0)

var score: int = 0
var running: bool = false
var _hud: Label
var _center_msg: Label
var _stars: Array = []

func _ready() -> void:
	custom_minimum_size = FIELD
	size = FIELD
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL

	var sb := StyleBoxFlat.new()
	sb.bg_color = BG
	sb.border_color = Color(0.2, 0.28, 0.42)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	add_theme_stylebox_override("panel", sb)

	_hud = Label.new()
	_hud.position = Vector2(10, 6)
	_hud.add_theme_font_size_override("font_size", 16)
	_hud.add_theme_color_override("font_color", ACCENT)
	add_child(_hud)

	_center_msg = Label.new()
	_center_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_msg.add_theme_font_size_override("font_size", 18)
	_center_msg.add_theme_color_override("font_color", STAR)
	_center_msg.size = Vector2(FIELD.x, 24)
	_center_msg.position = Vector2(0, FIELD.y * 0.5 - 12)
	add_child(_center_msg)

	# Static starfield backdrop.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	for i in range(48):
		_stars.append(Vector2(rng.randf() * FIELD.x, rng.randf() * FIELD.y))

func start() -> void:
	score = 0
	running = true
	_center_msg.text = ""
	grab_focus()
	_on_start()
	set_process(true)
	queue_redraw()

func end_game() -> void:
	if not running:
		return
	running = false
	finished.emit(score)

func set_hud(text: String) -> void:
	if is_instance_valid(_hud):
		_hud.text = text

func set_center(text: String) -> void:
	if is_instance_valid(_center_msg):
		_center_msg.text = text

func _process(delta: float) -> void:
	if running:
		_update(min(delta, 0.05))
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_on_key(event.keycode)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_click()

func _draw() -> void:
	# Backdrop drawn by the panel stylebox; add stars on top.
	for s in _stars:
		draw_circle(s, 1.0, Color(STAR.r, STAR.g, STAR.b, 0.5))
	_render()

# --- Virtual hooks (override in subclasses) ----------------------------------
func _on_start() -> void:
	pass

func _update(_delta: float) -> void:
	pass

func _render() -> void:
	pass

func _on_key(_keycode: int) -> void:
	pass

func _on_click() -> void:
	pass
