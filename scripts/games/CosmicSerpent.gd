extends "res://scripts/ArcadeGame.gd"
## Snake: pilot the serpent to collect star cores; each core grows you and
## scores a point, and the serpent speeds up.

const CELL := 20.0

var _cols := 0
var _rows := 0
var _body: Array = []       # Array[Vector2i], head last
var _dir := Vector2i(1, 0)
var _next_dir := Vector2i(1, 0)
var _food := Vector2i.ZERO
var _step := 0.16
var _acc := 0.0

func _on_start() -> void:
	_cols = int(FIELD.x / CELL)
	_rows = int(FIELD.y / CELL)
	_body = [Vector2i(4, _rows / 2), Vector2i(5, _rows / 2), Vector2i(6, _rows / 2)]
	_dir = Vector2i(1, 0)
	_next_dir = _dir
	_step = 0.16
	_acc = 0.0
	_place_food()
	set_hud("Length: 3")
	set_center("Arrows / WASD to steer")

func _place_food() -> void:
	while true:
		_food = Vector2i(randi() % _cols, randi() % _rows)
		if not _body.has(_food):
			return

func _on_key(keycode: int) -> void:
	var nd := _dir
	match keycode:
		KEY_UP, KEY_W: nd = Vector2i(0, -1)
		KEY_DOWN, KEY_S: nd = Vector2i(0, 1)
		KEY_LEFT, KEY_A: nd = Vector2i(-1, 0)
		KEY_RIGHT, KEY_D: nd = Vector2i(1, 0)
	if nd + _dir != Vector2i.ZERO:  # no 180° reversal
		_next_dir = nd

func _update(delta: float) -> void:
	set_center("")
	_acc += delta
	if _acc < _step:
		return
	_acc = 0.0
	_dir = _next_dir
	var head: Vector2i = _body[_body.size() - 1] + _dir
	if head.x < 0 or head.y < 0 or head.x >= _cols or head.y >= _rows or _body.has(head):
		end_game()
		return
	_body.append(head)
	if head == _food:
		score += 1
		set_hud("Length: %d" % _body.size())
		_step = max(0.06, _step - 0.005)
		_place_food()
	else:
		_body.remove_at(0)

func _render() -> void:
	draw_rect(Rect2(_food.x * CELL + 3, _food.y * CELL + 3, CELL - 6, CELL - 6), Color(1.0, 0.82, 0.35))
	for i in range(_body.size()):
		var seg: Vector2i = _body[i]
		var c := Color(0.45, 0.9, 0.6) if i == _body.size() - 1 else Color(0.3, 0.7, 0.85)
		draw_rect(Rect2(seg.x * CELL + 1, seg.y * CELL + 1, CELL - 2, CELL - 2), c)
