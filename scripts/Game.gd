extends Node
## Stellar Forge - core game state and logic (autoload singleton).
##
## A space mining-colony incremental game. The player mines Ore by clicking,
## buys automated Generators that mine Ore per second, purchases one-time
## Upgrades that multiply output, and prestiges ("Relocate Colony") to earn
## permanent Star Shard bonuses.

signal state_changed
signal generator_bought(index: int)
signal upgrade_bought(id: String)
signal prestiged(shards_gained: int)

const SAVE_PATH := "user://savegame.json"
const SAVE_VERSION := 1
const COST_GROWTH := 1.15          # cost multiplier per owned generator
const AUTOSAVE_INTERVAL := 15.0    # seconds
const MAX_OFFLINE_SECONDS := 60.0 * 60.0 * 8.0   # cap idle earnings at 8h

# --- Runtime state -----------------------------------------------------------
var ore: float = 0.0
var total_ore_earned: float = 0.0      # lifetime, used for prestige math
var ore_this_prestige: float = 0.0     # reset each prestige, used for shard calc
var manual_clicks: int = 0
var star_shards: int = 0               # prestige currency (permanent)
var play_time: float = 0.0
var last_saved_unix: int = 0

var generators: Array[Dictionary] = []
var upgrades: Array[Dictionary] = []

var _autosave_timer: float = 0.0

# --- Static definitions ------------------------------------------------------
# Generators: base_cost grows by COST_GROWTH^count; base_rate is ore/sec each.
const GENERATOR_DEFS := [
	{"id": "drone",      "name": "Mining Drone",       "desc": "A humble bot chipping away at asteroids.", "base_cost": 15.0,       "base_rate": 0.2},
	{"id": "excavator",  "name": "Ore Excavator",      "desc": "Heavy treads, hungry scoops.",             "base_cost": 100.0,      "base_rate": 1.0},
	{"id": "rig",        "name": "Drilling Rig",       "desc": "Bores deep into rocky cores.",             "base_cost": 1100.0,     "base_rate": 8.0},
	{"id": "refinery",   "name": "Refinery",           "desc": "Turns raw rubble into pure ore.",          "base_cost": 12000.0,    "base_rate": 47.0},
	{"id": "barge",      "name": "Ore Barge",          "desc": "Hauls megatons across the belt.",          "base_cost": 130000.0,   "base_rate": 260.0},
	{"id": "smelter",    "name": "Fusion Smelter",     "desc": "Star-hot processing at scale.",            "base_cost": 1400000.0,  "base_rate": 1400.0},
	{"id": "harvester",  "name": "Asteroid Harvester", "desc": "Eats whole asteroids for breakfast.",      "base_cost": 20000000.0, "base_rate": 7800.0},
	{"id": "foundry",    "name": "Orbital Foundry",    "desc": "A factory-moon in low orbit.",             "base_cost": 330000000.0,"base_rate": 44000.0},
	{"id": "quantum",    "name": "Quantum Extractor",  "desc": "Pulls ore from probable asteroids.",       "base_cost": 5100000000.0,"base_rate": 260000.0},
	{"id": "antimatter", "name": "Antimatter Rig",     "desc": "Mines matter that shouldn't exist.",       "base_cost": 75000000000.0,"base_rate": 1600000.0},
]

# Upgrades: one-time purchases.
#   kind "click_mult": multiplies manual click power.
#   kind "gen_mult":   multiplies a specific generator's rate (target = gen id).
#   kind "all_mult":   multiplies all generator rates.
# "req" is an optional unlock predicate: {gen_id: count} means owned >= count.
const UPGRADE_DEFS := [
	{"id": "gloves",     "name": "Reinforced Gloves",   "desc": "Manual mining x2.",                "kind": "click_mult", "value": 2.0,  "cost": 100.0,          "req": {}},
	{"id": "exosuit",    "name": "Powered Exosuit",     "desc": "Manual mining x2.",                "kind": "click_mult", "value": 2.0,  "cost": 5000.0,         "req": {}},
	{"id": "railpick",   "name": "Railgun Pickaxe",     "desc": "Manual mining x3.",                "kind": "click_mult", "value": 3.0,  "cost": 250000.0,       "req": {}},
	{"id": "drone_ai",   "name": "Drone Swarm AI",      "desc": "Mining Drones x2.",                "kind": "gen_mult",   "value": 2.0,  "cost": 500.0,          "req": {"drone": 10}},
	{"id": "drill_bits", "name": "Diamond Drill Bits",  "desc": "Drilling Rigs x2.",                "kind": "gen_mult",   "value": 2.0,  "cost": 20000.0,        "req": {"rig": 10}},
	{"id": "auto_barge", "name": "Autopilot Barges",    "desc": "Ore Barges x2.",                   "kind": "gen_mult",   "value": 2.0,  "cost": 2500000.0,      "req": {"barge": 10}},
	{"id": "overclock",  "name": "Colony Overclock",    "desc": "All generators x2.",               "kind": "all_mult",   "value": 2.0,  "cost": 1000000.0,      "req": {}},
	{"id": "nanite",     "name": "Nanite Retrofit",     "desc": "All generators x2.",               "kind": "all_mult",   "value": 2.0,  "cost": 100000000.0,    "req": {}},
	{"id": "singularity","name": "Singularity Core",    "desc": "All generators x3.",               "kind": "all_mult",   "value": 3.0,  "cost": 10000000000.0,  "req": {}},
]

# Each Star Shard grants this fraction of extra global production.
const SHARD_BONUS := 0.05
# Ore-per-prestige needed to earn the first shard (quadratic scaling).
const PRESTIGE_BASE := 1.0e9

# -----------------------------------------------------------------------------
func _ready() -> void:
	_init_generators()
	_init_upgrades()
	load_game()
	set_process(true)

func _init_generators() -> void:
	generators.clear()
	for def in GENERATOR_DEFS:
		generators.append({"id": def.id, "count": 0})

func _init_upgrades() -> void:
	upgrades.clear()
	for def in UPGRADE_DEFS:
		upgrades.append({"id": def.id, "bought": false})

# --- Main loop ---------------------------------------------------------------
func _process(delta: float) -> void:
	play_time += delta
	var gained := ore_per_second() * delta
	if gained > 0.0:
		_add_ore(gained)
	_autosave_timer += delta
	if _autosave_timer >= AUTOSAVE_INTERVAL:
		_autosave_timer = 0.0
		save_game()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_CRASH:
		save_game()

# --- Economy helpers ---------------------------------------------------------
func _add_ore(amount: float) -> void:
	ore += amount
	total_ore_earned += amount
	ore_this_prestige += amount

func global_multiplier() -> float:
	return 1.0 + float(star_shards) * SHARD_BONUS

func all_gen_multiplier() -> float:
	var m := 1.0
	for i in range(UPGRADE_DEFS.size()):
		if UPGRADE_DEFS[i].kind == "all_mult" and upgrades[i].bought:
			m *= float(UPGRADE_DEFS[i].value)
	return m

func gen_specific_multiplier(gen_id: String) -> float:
	var m := 1.0
	for i in range(UPGRADE_DEFS.size()):
		var def = UPGRADE_DEFS[i]
		if def.kind == "gen_mult" and upgrades[i].bought and _target_for(def.id) == gen_id:
			m *= float(def.value)
	return m

# The upgrade defs above encode their generator target via id prefix; map here.
func _target_for(upgrade_id: String) -> String:
	match upgrade_id:
		"drone_ai": return "drone"
		"drill_bits": return "rig"
		"auto_barge": return "barge"
		_: return ""

func click_multiplier() -> float:
	var m := 1.0
	for i in range(UPGRADE_DEFS.size()):
		if UPGRADE_DEFS[i].kind == "click_mult" and upgrades[i].bought:
			m *= float(UPGRADE_DEFS[i].value)
	return m

func click_power() -> float:
	return 1.0 * click_multiplier() * global_multiplier()

func generator_rate(index: int) -> float:
	## Ore/sec produced by ONE unit of generator [index], including all bonuses.
	var def = GENERATOR_DEFS[index]
	return float(def.base_rate) * gen_specific_multiplier(def.id) * all_gen_multiplier() * global_multiplier()

func generator_output(index: int) -> float:
	## Ore/sec produced by ALL owned units of generator [index].
	return generator_rate(index) * float(generators[index].count)

func ore_per_second() -> float:
	var total := 0.0
	for i in range(generators.size()):
		total += generator_output(i)
	return total

func generator_cost(index: int) -> float:
	var def = GENERATOR_DEFS[index]
	return float(def.base_cost) * pow(COST_GROWTH, generators[index].count)

func upgrade_unlocked(index: int) -> bool:
	if upgrades[index].bought:
		return false
	var req = UPGRADE_DEFS[index].req
	for gen_id in req.keys():
		var gi := _gen_index(gen_id)
		if gi < 0 or generators[gi].count < int(req[gen_id]):
			return false
	return true

func _gen_index(gen_id: String) -> int:
	for i in range(GENERATOR_DEFS.size()):
		if GENERATOR_DEFS[i].id == gen_id:
			return i
	return -1

# --- Player actions ----------------------------------------------------------
func do_click() -> void:
	manual_clicks += 1
	_add_ore(click_power())
	state_changed.emit()

func buy_generator(index: int) -> bool:
	var cost := generator_cost(index)
	if ore < cost:
		return false
	ore -= cost
	generators[index].count += 1
	generator_bought.emit(index)
	state_changed.emit()
	return true

func buy_upgrade(index: int) -> bool:
	if upgrades[index].bought:
		return false
	var cost := float(UPGRADE_DEFS[index].cost)
	if ore < cost:
		return false
	ore -= cost
	upgrades[index].bought = true
	upgrade_bought.emit(UPGRADE_DEFS[index].id)
	state_changed.emit()
	return true

func pending_shards() -> int:
	## Star Shards you'd earn by prestiging right now.
	if ore_this_prestige < PRESTIGE_BASE:
		return 0
	return int(floor(sqrt(ore_this_prestige / PRESTIGE_BASE)))

func can_prestige() -> bool:
	return pending_shards() > 0

func prestige() -> int:
	var gained := pending_shards()
	if gained <= 0:
		return 0
	star_shards += gained
	# Reset run progress but keep shards and lifetime totals.
	ore = 0.0
	ore_this_prestige = 0.0
	_init_generators()
	_init_upgrades()
	prestiged.emit(gained)
	state_changed.emit()
	save_game()
	return gained

# --- Save / Load -------------------------------------------------------------
func to_dict() -> Dictionary:
	var gen_counts: Array = []
	for g in generators:
		gen_counts.append(g.count)
	var up_bought: Dictionary = {}
	for u in upgrades:
		up_bought[u.id] = u.bought
	return {
		"version": SAVE_VERSION,
		"ore": ore,
		"total_ore_earned": total_ore_earned,
		"ore_this_prestige": ore_this_prestige,
		"manual_clicks": manual_clicks,
		"star_shards": star_shards,
		"play_time": play_time,
		"generators": gen_counts,
		"upgrades": up_bought,
		"saved_at": Time.get_unix_time_from_system(),
	}

func save_game() -> void:
	last_saved_unix = int(Time.get_unix_time_from_system())
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Stellar Forge: could not open save file for writing.")
		return
	f.store_string(JSON.stringify(to_dict()))
	f.close()

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var text := f.get_as_text()
	f.close()
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Stellar Forge: save file corrupt, starting fresh.")
		return
	ore = float(data.get("ore", 0.0))
	total_ore_earned = float(data.get("total_ore_earned", 0.0))
	ore_this_prestige = float(data.get("ore_this_prestige", 0.0))
	manual_clicks = int(data.get("manual_clicks", 0))
	star_shards = int(data.get("star_shards", 0))
	play_time = float(data.get("play_time", 0.0))
	var gen_counts = data.get("generators", [])
	for i in range(min(gen_counts.size(), generators.size())):
		generators[i].count = int(gen_counts[i])
	var up_bought = data.get("upgrades", {})
	for i in range(upgrades.size()):
		var id: String = upgrades[i].id
		upgrades[i].bought = bool(up_bought.get(id, false))
	_apply_offline_progress(int(data.get("saved_at", 0)))

func _apply_offline_progress(saved_at: int) -> void:
	if saved_at <= 0:
		return
	var now := int(Time.get_unix_time_from_system())
	var elapsed: float = clamp(float(now - saved_at), 0.0, MAX_OFFLINE_SECONDS)
	if elapsed <= 0.0:
		return
	var earned := ore_per_second() * elapsed
	if earned > 0.0:
		_add_ore(earned)
		last_offline_earned = earned
		last_offline_seconds = elapsed

var last_offline_earned: float = 0.0
var last_offline_seconds: float = 0.0

func wipe_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	ore = 0.0
	total_ore_earned = 0.0
	ore_this_prestige = 0.0
	manual_clicks = 0
	star_shards = 0
	play_time = 0.0
	_init_generators()
	_init_upgrades()
	state_changed.emit()

# --- Formatting --------------------------------------------------------------
const SUFFIXES := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]

static func fmt(value: float) -> String:
	if value < 1000.0:
		if value < 10.0 and value != floor(value):
			return "%.1f" % value
		return "%d" % int(value)
	var tier := 0
	var v := value
	while v >= 1000.0 and tier < SUFFIXES.size() - 1:
		v /= 1000.0
		tier += 1
	return "%.2f%s" % [v, SUFFIXES[tier]]

static func fmt_time(seconds: float) -> String:
	var s := int(seconds)
	var h := s / 3600
	var m := (s % 3600) / 60
	var sec := s % 60
	if h > 0:
		return "%dh %dm" % [h, m]
	if m > 0:
		return "%dm %ds" % [m, sec]
	return "%ds" % sec
