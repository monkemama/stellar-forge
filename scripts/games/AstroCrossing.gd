extends "res://scripts/ArcadeGame.gd"
## Crossy-Road style: hop across lanes of speeding shuttles to the far side.
## Each crossing scores a point and the traffic gets faster.

const ROW := 38.0
const PLAYER_W := 26.0
const CAR_W := 58.0
const CAR_SP := 165.0

var _lanes: Array = []      # per row: null (safe) or {dir, speed, offset}
var _rows := 0
var _prow := 0              # player row, 0 = bottom start
var _px := 0.0
var _speed_mult := 1.0

func _on_start() -> void:
	_rows = int(FIELD.y / ROW)
	_px = FIELD.x * 0.5
	_prow = 0
	_speed_mult = 1.0
	_gen_lanes()
	set_hud("Crossings: 0")
	set_center("Arrows / WASD to move · reach the top")

func _gen_lanes() -> void:
	_lanes.clear()
	for i in range(_rows):
		if i == 0 or i == _rows - 1:
			_lanes.append(null)  # safe start / goal
		elif randf() < 0.68:
			var dir := 1 if randf() < 0.5 else -1
			_lanes.append({"dir": dir, "speed": randf_range(70.0, 130.0) * _speed_mult, "offset": randf() * CAR_SP})
		else:
			_lanes.append(null)

func _row_y(row: int) -> float:
	# Row 0 at the bottom.
	return FIELD.y - ROW - float(row) * ROW

func _on_key(keycode: int) -> void:
	match keycode:
		KEY_UP, KEY_W:
			_prow += 1
			if _prow >= _rows - 1:
				score += 1
				set_hud("Crossings: %d" % score)
				_speed_mult += 0.12
				_prow = 0
				_gen_lanes()
		KEY_DOWN, KEY_S:
			_prow = max(0, _prow - 1)
		KEY_LEFT, KEY_A:
			_px = max(PLAYER_W * 0.5, _px - 40.0)
		KEY_RIGHT, KEY_D:
			_px = min(FIELD.x - PLAYER_W * 0.5, _px + 40.0)

func _update(delta: float) -> void:
	set_center("")
	for lane in _lanes:
		if lane != null:
			lane.offset = wrapf(lane.offset + lane.dir * lane.speed * delta, 0.0, CAR_SP)
	# Collision on player's lane.
	var lane = _lanes[_prow]
	if lane != null:
		var py := _row_y(_prow)
		for cx in _car_positions(lane):
			var car := Rect2(cx, py + 4, CAR_W, ROW - 8)
			var pl := Rect2(_px - PLAYER_W * 0.5, py + 4, PLAYER_W, ROW - 8)
			if car.intersects(pl):
				end_game()
				return

func _car_positions(lane: Dictionary) -> Array:
	var out: Array = []
	var k := -1
	while true:
		var x: float = lane.offset + float(k) * CAR_SP
		if x > FIELD.x:
			break
		out.append(x)
		k += 1
	return out

func _render() -> void:
	for i in range(_rows):
		var y := _row_y(i)
		var lane = _lanes[i]
		var col := Color(0.1, 0.16, 0.13) if lane == null else Color(0.14, 0.14, 0.2)
		if i == _rows - 1:
			col = Color(0.1, 0.22, 0.16)  # goal strip
		draw_rect(Rect2(0, y, FIELD.x, ROW - 2), col)
		if lane != null:
			var car_col := Color(0.9, 0.5, 0.35) if lane.dir > 0 else Color(0.45, 0.7, 1.0)
			for cx in _car_positions(lane):
				draw_rect(Rect2(cx, y + 5, CAR_W, ROW - 10), car_col)
	# Player.
	var py := _row_y(_prow)
	draw_rect(Rect2(_px - PLAYER_W * 0.5, py + 5, PLAYER_W, ROW - 10), Color(0.55, 0.95, 0.6))
