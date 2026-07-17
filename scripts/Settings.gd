extends Node
## Global game settings (autoload). Persisted to user://settings.json,
## independent of the save slots. Applies display, audio, graphics, cursor and
## exposes mouse sensitivity to the minigames.

signal settings_changed

const SETTINGS_PATH := "user://settings.json"

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1024, 600),
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
]
const WINDOW_MODES := ["Windowed", "Borderless", "Fullscreen"]
const QUALITY_NAMES := ["Low", "Medium", "High"]

var resolution_index: int = 1
var window_mode: int = 0            # 0 windowed, 1 borderless, 2 fullscreen
var master_volume: float = 0.9
var sfx_volume: float = 0.8
var music_volume: float = 0.6
var mouse_sensitivity: float = 1.0  # 0.2 .. 3.0, used by mouse-driven minigames
var graphics_quality: int = 2       # index into QUALITY_NAMES
var custom_cursor: bool = true

func _ready() -> void:
	_ensure_buses()
	load_settings()
	apply_all()

# --- Derived helpers ---------------------------------------------------------
func effects_enabled() -> bool:
	## Low quality disables animated glow/particles for performance.
	return graphics_quality >= 1

# --- Apply -------------------------------------------------------------------
func apply_all() -> void:
	apply_display()
	apply_audio()
	apply_graphics()
	apply_cursor()
	settings_changed.emit()

func apply_display() -> void:
	if window_mode == 2:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, window_mode == 1)
		var res: Vector2i = RESOLUTIONS[clampi(resolution_index, 0, RESOLUTIONS.size() - 1)]
		DisplayServer.window_set_size(res)
		_center_window(res)

func _center_window(res: Vector2i) -> void:
	var screen := DisplayServer.screen_get_size()
	DisplayServer.window_set_position((screen - res) / 2)

func apply_audio() -> void:
	_set_bus_volume("Master", master_volume)
	_set_bus_volume("SFX", sfx_volume)
	_set_bus_volume("Music", music_volume)

func apply_graphics() -> void:
	if graphics_quality >= 2:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0 if graphics_quality >= 1 else 60

func apply_cursor() -> void:
	if custom_cursor:
		var tex := _make_cursor_texture()
		Input.set_custom_mouse_cursor(tex, Input.CURSOR_ARROW, Vector2(12, 12))
	else:
		Input.set_custom_mouse_cursor(null)

# --- Audio buses -------------------------------------------------------------
func _ensure_buses() -> void:
	for bus_name in ["SFX", "Music"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")

func _set_bus_volume(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear, 0.0001, 1.0)))

# --- Cursor image ------------------------------------------------------------
func _make_cursor_texture() -> ImageTexture:
	var size := 24
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(12, 12)
	var cyan := Color(0.45, 0.85, 1.0, 1.0)
	var glow := Color(0.45, 0.85, 1.0, 0.35)
	for y in range(size):
		for x in range(size):
			var p := Vector2(x, y)
			var d := p.distance_to(c)
			# Ring at radius ~8.
			if abs(d - 8.0) < 1.2:
				img.set_pixel(x, y, cyan)
			elif abs(d - 8.0) < 2.4:
				img.set_pixel(x, y, glow)
			# Center dot.
			elif d < 1.6:
				img.set_pixel(x, y, cyan)
	# Cross ticks.
	for i in range(3):
		_plot(img, 12, i, cyan)             # top
		_plot(img, 12, size - 1 - i, cyan)  # bottom
		_plot(img, i, 12, cyan)             # left
		_plot(img, size - 1 - i, 12, cyan)  # right
	return ImageTexture.create_from_image(img)

func _plot(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)

# --- Persistence -------------------------------------------------------------
func to_dict() -> Dictionary:
	return {
		"resolution_index": resolution_index,
		"window_mode": window_mode,
		"master_volume": master_volume,
		"sfx_volume": sfx_volume,
		"music_volume": music_volume,
		"mouse_sensitivity": mouse_sensitivity,
		"graphics_quality": graphics_quality,
		"custom_cursor": custom_cursor,
	}

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(to_dict()))
	f.close()

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	resolution_index = int(data.get("resolution_index", resolution_index))
	window_mode = int(data.get("window_mode", window_mode))
	master_volume = float(data.get("master_volume", master_volume))
	sfx_volume = float(data.get("sfx_volume", sfx_volume))
	music_volume = float(data.get("music_volume", music_volume))
	mouse_sensitivity = float(data.get("mouse_sensitivity", mouse_sensitivity))
	graphics_quality = int(data.get("graphics_quality", graphics_quality))
	custom_cursor = bool(data.get("custom_cursor", custom_cursor))
