extends "res://scripts/ArcadeGame.gd"
## Breakout: bounce the core off your paddle to shatter meteor bricks. The
## paddle tracks the mouse, scaled by the Settings mouse sensitivity. Clearing
## a wave spawns a faster, denser one — endless.

const PADDLE_W := 84.0
const PADDLE_H := 12.0
const BALL_R := 7.0
const COLS := 9
const ROWS := 4

var _paddle_x := 0.0
var _last_mx := -1.0
var _ball := Vector2.ZERO
var _vel := Vector2.ZERO
var _bricks: Array = []      # {rect, color}
var _speed := 260.0
var _wave := 1

func _on_start() -> void:
	_paddle_x = FIELD.x * 0.5
	_last_mx = -1.0
	_speed = 260.0
	_wave = 1
	_reset_ball()
	_build_bricks()
	set_hud("Score: 0")
	set_center("Move the mouse to aim the paddle")

func _reset_ball() -> void:
	_ball = Vector2(FIELD.x * 0.5, FIELD.y - 60.0)
	var ang := randf_range(-0.6, 0.6) - PI * 0.5
	_vel = Vector2(cos(ang), sin(ang)) * _speed

func _build_bricks() -> void:
	_bricks.clear()
	var pad := 6.0
	var bw := (FIELD.x - pad * (COLS + 1)) / COLS
	var bh := 18.0
	for r in range(ROWS):
		for c in range(COLS):
			var x := pad + c * (bw + pad)
			var y := 40.0 + r * (bh + pad)
			var hue := Color.from_hsv(0.55 + 0.1 * r, 0.5, 0.9)
			_bricks.append({"rect": Rect2(x, y, bw, bh), "color": hue})

func _update(delta: float) -> void:
	set_center("")
	# Paddle follows mouse movement scaled by sensitivity.
	var mx := get_local_mouse_position().x
	if _last_mx < 0.0:
		_last_mx = mx
	_paddle_x += (mx - _last_mx) * Settings.mouse_sensitivity
	_last_mx = mx
	_paddle_x = clampf(_paddle_x, PADDLE_W * 0.5, FIELD.x - PADDLE_W * 0.5)

	_ball += _vel * delta
	if _ball.x < BALL_R:
		_ball.x = BALL_R; _vel.x = abs(_vel.x)
	elif _ball.x > FIELD.x - BALL_R:
		_ball.x = FIELD.x - BALL_R; _vel.x = -abs(_vel.x)
	if _ball.y < BALL_R:
		_ball.y = BALL_R; _vel.y = abs(_vel.y)

	# Paddle bounce.
	var py := FIELD.y - 24.0
	if _ball.y + BALL_R >= py and _ball.y < py + PADDLE_H and abs(_ball.x - _paddle_x) < PADDLE_W * 0.5 + BALL_R:
		_vel.y = -abs(_vel.y)
		_vel.x = (_ball.x - _paddle_x) / (PADDLE_W * 0.5) * _speed
		_vel = _vel.normalized() * _speed
		_ball.y = py - BALL_R

	if _ball.y - BALL_R > FIELD.y:
		end_game()
		return

	# Brick collisions.
	for i in range(_bricks.size()):
		var b: Dictionary = _bricks[i]
		if (b.rect as Rect2).grow(BALL_R).has_point(_ball):
			_bricks.remove_at(i)
			score += 1
			set_hud("Score: %d" % score)
			var r: Rect2 = b.rect
			# Reflect on the axis of least penetration.
			if _ball.x < r.position.x or _ball.x > r.position.x + r.size.x:
				_vel.x = -_vel.x
			else:
				_vel.y = -_vel.y
			break

	if _bricks.is_empty():
		_wave += 1
		_speed += 40.0
		_build_bricks()
		_reset_ball()

func _render() -> void:
	for b in _bricks:
		draw_rect(b.rect, b.color)
	var py := FIELD.y - 24.0
	draw_rect(Rect2(_paddle_x - PADDLE_W * 0.5, py, PADDLE_W, PADDLE_H), Color(0.55, 0.85, 1.0))
	draw_circle(_ball, BALL_R, Color(1.0, 0.9, 0.6))
