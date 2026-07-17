extends "res://scripts/ArcadeGame.gd"
## Flappy-Bird style: flap a probe through gaps between asteroid columns.
## Score = columns passed; difficulty ramps as you go.

const GRAVITY := 900.0
const FLAP := -320.0
const PROBE_X := 120.0
const PROBE_R := 12.0
const GAP := 140.0
const COL_W := 46.0

var _y := 0.0
var _vy := 0.0
var _cols: Array = []      # {x, gap_y, passed}
var _spawn := 0.0
var _speed := 150.0

func _on_start() -> void:
	_y = FIELD.y * 0.5
	_vy = 0.0
	_cols.clear()
	_spawn = 0.0
	_speed = 150.0
	set_hud("Score: 0")
	set_center("Click or SPACE to flap")

func _flap() -> void:
	_vy = FLAP

func _on_click() -> void:
	_flap()

func _on_key(keycode: int) -> void:
	if keycode == KEY_SPACE or keycode == KEY_UP:
		_flap()

func _update(delta: float) -> void:
	set_center("")
	_vy += GRAVITY * delta
	_y += _vy * delta
	_speed += delta * 6.0

	_spawn -= delta
	if _spawn <= 0.0:
		_spawn = (COL_W + 190.0) / _speed
		_cols.append({"x": FIELD.x + COL_W, "gap_y": randf_range(70.0, FIELD.y - 70.0 - GAP), "passed": false})

	for c in _cols:
		c.x -= _speed * delta
		if not c.passed and c.x + COL_W < PROBE_X:
			c.passed = true
			score += 1
			set_hud("Score: %d" % score)
	while _cols.size() > 0 and _cols[0].x < -COL_W:
		_cols.remove_at(0)

	# Collisions.
	if _y - PROBE_R < 0.0 or _y + PROBE_R > FIELD.y:
		end_game()
		return
	for c in _cols:
		if PROBE_X + PROBE_R > c.x and PROBE_X - PROBE_R < c.x + COL_W:
			if _y - PROBE_R < c.gap_y or _y + PROBE_R > c.gap_y + GAP:
				end_game()
				return

func _render() -> void:
	var rock := Color(0.32, 0.28, 0.36)
	var edge := Color(0.5, 0.42, 0.55)
	for c in _cols:
		draw_rect(Rect2(c.x, 0, COL_W, c.gap_y), rock)
		draw_rect(Rect2(c.x, c.gap_y + GAP, COL_W, FIELD.y - c.gap_y - GAP), rock)
		draw_rect(Rect2(c.x, c.gap_y - 6, COL_W, 6), edge)
		draw_rect(Rect2(c.x, c.gap_y + GAP, COL_W, 6), edge)
	# Probe.
	draw_circle(Vector2(PROBE_X, _y), PROBE_R + 3.0, Color(0.35, 0.78, 1.0, 0.25))
	draw_circle(Vector2(PROBE_X, _y), PROBE_R, Color(0.55, 0.85, 1.0))
	draw_circle(Vector2(PROBE_X + 4, _y - 3), 3.0, Color(0.1, 0.15, 0.25))
