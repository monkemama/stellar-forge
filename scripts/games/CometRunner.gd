extends "res://scripts/ArcadeGame.gd"
## Endless-runner (Dino/Chrome style): sprint across the surface and jump the
## crystal spikes. Score climbs the further you run, and it keeps speeding up.

const GROUND := 330.0
const RUN_X := 80.0
const P_W := 26.0
const P_H := 32.0
const GRAVITY := 1500.0
const JUMP := -520.0

var _y := 0.0
var _vy := 0.0
var _on_ground := true
var _obs: Array = []       # {x, w, h}
var _speed := 240.0
var _spawn := 0.0

func _on_start() -> void:
	_y = GROUND - P_H
	_vy = 0.0
	_on_ground = true
	_obs.clear()
	_speed = 240.0
	_spawn = 0.6
	set_hud("Score: 0")
	set_center("SPACE / click / UP to jump")

func _jump() -> void:
	if _on_ground:
		_vy = JUMP
		_on_ground = false

func _on_click() -> void:
	_jump()

func _on_key(keycode: int) -> void:
	if keycode == KEY_SPACE or keycode == KEY_UP or keycode == KEY_W:
		_jump()

func _update(delta: float) -> void:
	set_center("")
	_speed += delta * 8.0
	_vy += GRAVITY * delta
	_y += _vy * delta
	if _y >= GROUND - P_H:
		_y = GROUND - P_H
		_vy = 0.0
		_on_ground = true

	_spawn -= delta
	if _spawn <= 0.0:
		_spawn = randf_range(0.9, 1.5) * (240.0 / _speed) + 0.35
		var h := randf_range(24.0, 52.0)
		_obs.append({"x": FIELD.x + 20.0, "w": randf_range(16.0, 30.0), "h": h})

	var pl := Rect2(RUN_X, _y, P_W, P_H)
	for o in _obs:
		o.x -= _speed * delta
		if not o.get("passed", false) and o.x + o.w < RUN_X:
			o["passed"] = true
			score += 1
			set_hud("Score: %d" % score)
		var orect := Rect2(o.x, GROUND - o.h, o.w, o.h)
		if orect.intersects(pl):
			end_game()
			return
	while _obs.size() > 0 and _obs[0].x < -40.0:
		_obs.remove_at(0)

func _render() -> void:
	draw_rect(Rect2(0, GROUND, FIELD.x, FIELD.y - GROUND), Color(0.12, 0.12, 0.18))
	draw_line(Vector2(0, GROUND), Vector2(FIELD.x, GROUND), Color(0.4, 0.45, 0.6), 2.0)
	for o in _obs:
		draw_colored_polygon(PackedVector2Array([
			Vector2(o.x, GROUND), Vector2(o.x + o.w * 0.5, GROUND - o.h), Vector2(o.x + o.w, GROUND)]),
			Color(0.72, 0.55, 1.0))
	draw_rect(Rect2(RUN_X, _y, P_W, P_H), Color(0.55, 0.95, 0.6))
