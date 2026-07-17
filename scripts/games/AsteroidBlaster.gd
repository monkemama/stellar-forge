extends "res://scripts/ArcadeGame.gd"
## Space-Invaders style: sweep the descending asteroid swarm. Clear a wave and
## a faster, lower one drops in. If the swarm reaches your ship it's over.

const SHIP_Y := 356.0
const SHIP_W := 34.0
const SHIP_SPEED := 300.0
const A_COLS := 8
const A_ROWS := 3
const A_SIZE := 22.0

var _ship_x := 0.0
var _aliens: Array = []      # Vector2 centers
var _bullets: Array = []     # Vector2
var _dir := 1.0
var _speed := 40.0
var _cooldown := 0.0
var _wave := 1

func _on_start() -> void:
	_ship_x = FIELD.x * 0.5
	_speed = 40.0
	_wave = 1
	_bullets.clear()
	_spawn_wave(0.0)
	set_hud("Score: 0")
	set_center("← → move · SPACE fire")

func _spawn_wave(y0: float) -> void:
	_aliens.clear()
	_dir = 1.0
	for r in range(A_ROWS):
		for c in range(A_COLS):
			_aliens.append(Vector2(60.0 + c * 50.0, 50.0 + y0 + r * 40.0))

func _on_key(keycode: int) -> void:
	if keycode == KEY_SPACE or keycode == KEY_UP:
		if _cooldown <= 0.0:
			_bullets.append(Vector2(_ship_x, SHIP_Y - 14.0))
			_cooldown = 0.28

func _update(delta: float) -> void:
	set_center("")
	_cooldown -= delta
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		_ship_x -= SHIP_SPEED * delta
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		_ship_x += SHIP_SPEED * delta
	_ship_x = clampf(_ship_x, SHIP_W * 0.5, FIELD.x - SHIP_W * 0.5)

	# Swarm movement.
	var edge := false
	for a in _aliens:
		a.x += _dir * _speed * delta
		if a.x < 20.0 or a.x > FIELD.x - 20.0:
			edge = true
	if edge:
		_dir = -_dir
		for a in _aliens:
			a.y += 18.0
			if a.y >= SHIP_Y - 12.0:
				end_game()
				return

	# Bullets.
	for b in _bullets:
		b.y -= 460.0 * delta
	for bi in range(_bullets.size() - 1, -1, -1):
		if _bullets[bi].y < -10.0:
			_bullets.remove_at(bi)
			continue
		for ai in range(_aliens.size() - 1, -1, -1):
			if _bullets[bi].distance_to(_aliens[ai]) < A_SIZE * 0.7:
				_aliens.remove_at(ai)
				_bullets.remove_at(bi)
				score += 1
				set_hud("Score: %d" % score)
				break

	if _aliens.is_empty():
		_wave += 1
		_speed += 18.0
		_spawn_wave(min(float(_wave) * 8.0, 60.0))

func _render() -> void:
	for a in _aliens:
		draw_rect(Rect2(a.x - A_SIZE * 0.5, a.y - A_SIZE * 0.5, A_SIZE, A_SIZE), Color(0.85, 0.5, 0.95))
		draw_rect(Rect2(a.x - 8, a.y - 2, 16, 4), Color(0.2, 0.1, 0.25))
	for b in _bullets:
		draw_rect(Rect2(b.x - 2, b.y - 8, 4, 12), Color(1.0, 0.9, 0.5))
	# Ship.
	var p := Vector2(_ship_x, SHIP_Y)
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, -14), p + Vector2(-SHIP_W * 0.5, 12), p + Vector2(SHIP_W * 0.5, 12)]),
		Color(0.55, 0.85, 1.0))
