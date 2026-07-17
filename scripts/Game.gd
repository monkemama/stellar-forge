extends Node
## Stellar Forge - core game state and logic (autoload singleton).
##
## A space mining-colony incremental game. The player mines Ore by clicking,
## buys automated Generators that mine Ore per second, purchases one-time
## Upgrades that multiply output, and prestiges across two layers:
##   1. "Relocate Colony"  -> Star Shards (permanent +production).
##   2. "Reincarnate"      -> Crystals, spent in a permanent Skill Tree.

signal state_changed
signal generator_bought(index: int)
signal upgrade_bought(id: String)
signal prestiged(shards_gained: int)
signal reincarnated(crystals_gained: int)
signal skill_bought(id: String)

const LEGACY_SAVE_PATH := "user://savegame.json"
const SAVE_VERSION := 2
const SLOT_COUNT := 3
const COST_GROWTH := 1.15          # cost multiplier per owned generator
const AUTOSAVE_INTERVAL := 15.0    # seconds
const MAX_OFFLINE_SECONDS := 60.0 * 60.0 * 8.0   # cap idle earnings at 8h

# --- Runtime state -----------------------------------------------------------
var ore: float = 0.0
var total_ore_earned: float = 0.0      # lifetime, used for prestige math
var ore_this_prestige: float = 0.0     # reset each prestige, used for shard calc
var manual_clicks: int = 0
var star_shards: int = 0               # layer-1 prestige currency (this reincarnation)
var play_time: float = 0.0
var last_saved_unix: int = 0

# Which save slot (1..SLOT_COUNT) is currently loaded. 0 = none (main menu).
var current_slot: int = 0

# Reincarnation (layer-2 prestige).
var crystals: int = 0                  # spendable skill-tree currency
var total_crystals_earned: int = 0     # lifetime, informational
var shards_this_reincarnation: int = 0 # star shards earned since last reincarnation
var reincarnations: int = 0            # times reincarnated

var generators: Array[Dictionary] = []
var upgrades: Array[Dictionary] = []
var skills: Dictionary = {}            # skill id -> current level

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

# --- Reincarnation (layer 2) -------------------------------------------------
# Star Shards (this reincarnation) needed to earn the first Crystal.
const REINCARNATE_BASE := 5
# Minimum shards required before you can reincarnate at all.
const REINCARNATE_MIN_SHARDS := 5

# Skill tree. Each node has levels; buying level n costs base_cost*(current+1)
# Crystals. "effect"/"per_level" describe the bonus. "req" gates unlocking:
#   {skill_id: level} means that skill must be at >= level.
# effect kinds:
#   prod_mult   -> +per_level fraction to ALL production, per level
#   click_mult  -> +per_level fraction to click power, per level
#   shard_mult  -> +per_level fraction to Star Shard gains, per level
#   cost_down   -> generators cheaper by per_level fraction, per level (capped)
#   shard_bonus -> +per_level added to each shard's production bonus, per level
#   offline     -> +per_level fraction to offline earnings, per level
#   crystal_mult-> +per_level fraction to Crystal gains, per level
# Nodes are laid out radially: "ring" is distance from the central hub (1..4)
# and "ang" is the angle in degrees. The Skill Tree UI draws edges from each
# node to the skills listed in its "req". "branch" groups a spoke thematically.
const SKILL_DEFS := [
	# --- Extraction spoke (production) ---
	{"id": "ore_affinity",    "name": "Ore Affinity",      "desc": "+10% all production.",          "effect": "prod_mult",   "per_level": 0.10, "max": 10, "base_cost": 1,  "branch": "Extraction", "ring": 1, "ang": 200, "req": {}},
	{"id": "deep_core",       "name": "Deep Core Drilling","desc": "+15% all production.",          "effect": "prod_mult",   "per_level": 0.15, "max": 8,  "base_cost": 2,  "branch": "Extraction", "ring": 2, "ang": 210, "req": {"ore_affinity": 3}},
	{"id": "plasma_cutters",  "name": "Plasma Cutters",    "desc": "+25% all production.",          "effect": "prod_mult",   "per_level": 0.25, "max": 6,  "base_cost": 4,  "branch": "Extraction", "ring": 3, "ang": 202, "req": {"deep_core": 2}},
	{"id": "ascendant",       "name": "Ascendant Core",    "desc": "+50% all production.",          "effect": "prod_mult",   "per_level": 0.50, "max": 5,  "base_cost": 8,  "branch": "Extraction", "ring": 4, "ang": 210, "req": {"plasma_cutters": 1}},
	# --- Kinetics spoke (manual click) ---
	{"id": "master_miner",    "name": "Master Miner",      "desc": "+25% manual click power.",      "effect": "click_mult",  "per_level": 0.25, "max": 10, "base_cost": 1,  "branch": "Kinetics", "ring": 1, "ang": 150, "req": {}},
	{"id": "kinetic_amp",     "name": "Kinetic Amplifier", "desc": "+50% manual click power.",      "effect": "click_mult",  "per_level": 0.50, "max": 8,  "base_cost": 2,  "branch": "Kinetics", "ring": 2, "ang": 140, "req": {"master_miner": 3}},
	{"id": "railgun_mastery", "name": "Railgun Mastery",   "desc": "+100% manual click power.",     "effect": "click_mult",  "per_level": 1.00, "max": 6,  "base_cost": 4,  "branch": "Kinetics", "ring": 3, "ang": 148, "req": {"kinetic_amp": 2}},
	{"id": "graviton_pick",   "name": "Graviton Pick",     "desc": "+200% manual click power.",     "effect": "click_mult",  "per_level": 2.00, "max": 5,  "base_cost": 8,  "branch": "Kinetics", "ring": 4, "ang": 140, "req": {"railgun_mastery": 1}},
	# --- Stellar spoke (star shards) ---
	{"id": "shard_attune",    "name": "Shard Attunement",  "desc": "+5% Star Shards on Relocate.",  "effect": "shard_mult",  "per_level": 0.05, "max": 10, "base_cost": 2,  "branch": "Stellar", "ring": 1, "ang": 30,  "req": {"ore_affinity": 3}},
	{"id": "starforged",      "name": "Starforged",        "desc": "+1% per-shard production.",      "effect": "shard_bonus", "per_level": 0.01, "max": 5,  "base_cost": 3,  "branch": "Stellar", "ring": 2, "ang": 22,  "req": {"shard_attune": 2}},
	{"id": "nova_resonance",  "name": "Nova Resonance",    "desc": "+10% Star Shards on Relocate.", "effect": "shard_mult",  "per_level": 0.10, "max": 5,  "base_cost": 5,  "branch": "Stellar", "ring": 3, "ang": 32,  "req": {"starforged": 2}},
	{"id": "pulsar_core",     "name": "Pulsar Core",       "desc": "+2% per-shard production.",      "effect": "shard_bonus", "per_level": 0.02, "max": 5,  "base_cost": 8,  "branch": "Stellar", "ring": 4, "ang": 24,  "req": {"nova_resonance": 1}},
	# --- Logistics spoke (cheaper generators) ---
	{"id": "bulk_discount",   "name": "Bulk Logistics",    "desc": "Generators 3% cheaper.",        "effect": "cost_down",   "per_level": 0.03, "max": 10, "base_cost": 2,  "branch": "Logistics", "ring": 1, "ang": 330, "req": {}},
	{"id": "supply_lines",    "name": "Supply Lines",      "desc": "Generators 2% cheaper.",        "effect": "cost_down",   "per_level": 0.02, "max": 10, "base_cost": 3,  "branch": "Logistics", "ring": 2, "ang": 338, "req": {"bulk_discount": 3}},
	{"id": "auto_logistics",  "name": "Autologistics",     "desc": "Generators 2% cheaper.",        "effect": "cost_down",   "per_level": 0.02, "max": 5,  "base_cost": 5,  "branch": "Logistics", "ring": 3, "ang": 328, "req": {"supply_lines": 2}},
	{"id": "nano_forge",      "name": "Nano Forge",        "desc": "+20% all production.",           "effect": "prod_mult",   "per_level": 0.20, "max": 5,  "base_cost": 8,  "branch": "Logistics", "ring": 4, "ang": 336, "req": {"auto_logistics": 1}},
	# --- Temporal spoke (offline / idle) ---
	{"id": "idle_mastery",    "name": "Idle Mastery",      "desc": "+25% offline earnings.",        "effect": "offline",     "per_level": 0.25, "max": 5,  "base_cost": 3,  "branch": "Temporal", "ring": 1, "ang": 90,  "req": {}},
	{"id": "stasis_field",    "name": "Stasis Field",      "desc": "+50% offline earnings.",        "effect": "offline",     "per_level": 0.50, "max": 5,  "base_cost": 4,  "branch": "Temporal", "ring": 2, "ang": 98,  "req": {"idle_mastery": 2}},
	{"id": "chronal_engine",  "name": "Chronal Engine",    "desc": "+100% offline earnings.",       "effect": "offline",     "per_level": 1.00, "max": 5,  "base_cost": 6,  "branch": "Temporal", "ring": 3, "ang": 88,  "req": {"stasis_field": 2}},
	{"id": "time_dilation",   "name": "Time Dilation",     "desc": "+25% all production.",           "effect": "prod_mult",   "per_level": 0.25, "max": 5,  "base_cost": 8,  "branch": "Temporal", "ring": 4, "ang": 96,  "req": {"chronal_engine": 1}},
	# --- Void spoke (crystals) ---
	{"id": "crystal_res",     "name": "Crystal Resonance", "desc": "+10% Crystals on Reincarnate.", "effect": "crystal_mult","per_level": 0.10, "max": 5,  "base_cost": 5,  "branch": "Void", "ring": 1, "ang": 270, "req": {}},
	{"id": "void_harvest",    "name": "Void Harvest",      "desc": "+15% Crystals on Reincarnate.", "effect": "crystal_mult","per_level": 0.15, "max": 5,  "base_cost": 6,  "branch": "Void", "ring": 2, "ang": 262, "req": {"crystal_res": 2}},
	{"id": "singularity_core","name": "Singularity Core",  "desc": "+50% all production.",           "effect": "prod_mult",   "per_level": 0.50, "max": 5,  "base_cost": 8,  "branch": "Void", "ring": 3, "ang": 272, "req": {"void_harvest": 2}},
	{"id": "event_horizon",   "name": "Event Horizon",     "desc": "+25% Crystals on Reincarnate.", "effect": "crystal_mult","per_level": 0.25, "max": 5,  "base_cost": 10, "branch": "Void", "ring": 4, "ang": 264, "req": {"singularity_core": 1}},
]

# -----------------------------------------------------------------------------
func _ready() -> void:
	_init_generators()
	_init_upgrades()
	_init_skills()
	# The main menu decides which slot to load; don't auto-load here.
	set_process(true)

func _init_generators() -> void:
	generators.clear()
	for def in GENERATOR_DEFS:
		generators.append({"id": def.id, "count": 0})

func _init_upgrades() -> void:
	upgrades.clear()
	for def in UPGRADE_DEFS:
		upgrades.append({"id": def.id, "bought": false})

func _init_skills() -> void:
	## Skills persist through reincarnation, so only create missing entries.
	for def in SKILL_DEFS:
		if not skills.has(def.id):
			skills[def.id] = 0

# --- Main loop ---------------------------------------------------------------
func _process(delta: float) -> void:
	if current_slot == 0:
		return  # sitting in the main menu; no simulation.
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

func shard_bonus_each() -> float:
	## Production bonus contributed by each Star Shard (boosted by Starforged).
	return SHARD_BONUS + skill_effect("shard_bonus")

func global_multiplier() -> float:
	var shard_bonus := 1.0 + float(star_shards) * shard_bonus_each()
	var skill_bonus := 1.0 + skill_effect("prod_mult")
	return shard_bonus * skill_bonus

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

# --- Skill tree helpers ------------------------------------------------------
func skill_level(skill_id: String) -> int:
	return int(skills.get(skill_id, 0))

func _skill_def(skill_id: String) -> Dictionary:
	for def in SKILL_DEFS:
		if def.id == skill_id:
			return def
	return {}

func skill_def_index(index: int) -> Dictionary:
	return SKILL_DEFS[index]

## Summed effect fraction across every skill of a given effect kind.
func skill_effect(effect: String) -> float:
	var total := 0.0
	for def in SKILL_DEFS:
		if def.effect == effect:
			total += float(def.per_level) * float(skill_level(def.id))
	return total

func skill_at_max(skill_id: String) -> bool:
	return skill_level(skill_id) >= int(_skill_def(skill_id).max)

func skill_cost(skill_id: String) -> int:
	## Cost in Crystals to buy the NEXT level.
	var def := _skill_def(skill_id)
	return int(def.base_cost) * (skill_level(skill_id) + 1)

func skill_unlocked(skill_id: String) -> bool:
	var req = _skill_def(skill_id).req
	for req_id in req.keys():
		if skill_level(req_id) < int(req[req_id]):
			return false
	return true

func click_multiplier() -> float:
	var m := 1.0
	for i in range(UPGRADE_DEFS.size()):
		if UPGRADE_DEFS[i].kind == "click_mult" and upgrades[i].bought:
			m *= float(UPGRADE_DEFS[i].value)
	return m * (1.0 + skill_effect("click_mult"))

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

func cost_discount() -> float:
	## Fraction off generator costs from the Bulk Logistics skill (capped 90%).
	return clamp(skill_effect("cost_down"), 0.0, 0.9)

func generator_cost(index: int) -> float:
	var def = GENERATOR_DEFS[index]
	var base := float(def.base_cost) * pow(COST_GROWTH, generators[index].count)
	return base * (1.0 - cost_discount())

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
	## Star Shards you'd earn by prestiging right now (boosted by Shard Attunement).
	if ore_this_prestige < PRESTIGE_BASE:
		return 0
	var base := sqrt(ore_this_prestige / PRESTIGE_BASE)
	return int(floor(base * (1.0 + skill_effect("shard_mult"))))

func can_prestige() -> bool:
	return pending_shards() > 0

func prestige() -> int:
	var gained := pending_shards()
	if gained <= 0:
		return 0
	star_shards += gained
	shards_this_reincarnation += gained
	# Reset run progress but keep shards and lifetime totals.
	ore = 0.0
	ore_this_prestige = 0.0
	_init_generators()
	_init_upgrades()
	prestiged.emit(gained)
	state_changed.emit()
	save_game()
	return gained

# --- Reincarnation (layer 2) -------------------------------------------------
func pending_crystals() -> int:
	## Crystals you'd earn by reincarnating right now (boosted by Crystal Resonance).
	if shards_this_reincarnation < REINCARNATE_MIN_SHARDS:
		return 0
	var base := sqrt(float(shards_this_reincarnation) / float(REINCARNATE_BASE))
	return int(floor(base * (1.0 + skill_effect("crystal_mult"))))

func can_reincarnate() -> bool:
	return pending_crystals() > 0

func reincarnate() -> int:
	var gained := pending_crystals()
	if gained <= 0:
		return 0
	crystals += gained
	total_crystals_earned += gained
	reincarnations += 1
	# Deep reset: wipe ore, generators, upgrades AND star shards.
	# Skills (bought with crystals) are kept.
	ore = 0.0
	ore_this_prestige = 0.0
	star_shards = 0
	shards_this_reincarnation = 0
	_init_generators()
	_init_upgrades()
	reincarnated.emit(gained)
	state_changed.emit()
	save_game()
	return gained

func buy_skill(skill_id: String) -> bool:
	if not skill_unlocked(skill_id) or skill_at_max(skill_id):
		return false
	var cost := skill_cost(skill_id)
	if crystals < cost:
		return false
	crystals -= cost
	skills[skill_id] = skill_level(skill_id) + 1
	skill_bought.emit(skill_id)
	state_changed.emit()
	save_game()
	return true

# --- Arcade / minigames ------------------------------------------------------
signal reward_granted(ore_amount: float, crystal_amount: int)

func arcade_unlocked() -> bool:
	## Minigames become available after the first Reincarnation.
	return reincarnations >= 1

func arcade_power() -> float:
	## Scales minigame rewards with overall progress. Grows with reincarnations,
	## star shards and lifetime crystals so rewards "get better the better you become".
	return 1.0 + float(reincarnations) * 0.75 + float(star_shards) * 0.05 + float(total_crystals_earned) * 0.1

## Ore reward for a minigame win: `base_ore_units` scaled by progress and
## current production so it stays relevant late-game.
func arcade_ore_reward(base_ore_units: float) -> float:
	var floor_reward := base_ore_units * 50.0 * arcade_power()
	var income_reward := ore_per_second() * base_ore_units * 20.0
	return max(floor_reward, income_reward)

func grant_ore(amount: float) -> void:
	if amount <= 0.0:
		return
	_add_ore(amount)
	reward_granted.emit(amount, 0)
	state_changed.emit()

func grant_crystals(amount: int) -> void:
	if amount <= 0:
		return
	crystals += amount
	total_crystals_earned += amount
	reward_granted.emit(0.0, amount)
	state_changed.emit()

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
		"crystals": crystals,
		"total_crystals_earned": total_crystals_earned,
		"shards_this_reincarnation": shards_this_reincarnation,
		"reincarnations": reincarnations,
		"skills": skills.duplicate(),
		"saved_at": Time.get_unix_time_from_system(),
	}

# --- Slot management ---------------------------------------------------------
func save_path(slot: int) -> String:
	return "user://save_slot_%d.json" % slot

func reset_state() -> void:
	## Reset all runtime state to a brand-new colony (does not touch files).
	ore = 0.0
	total_ore_earned = 0.0
	ore_this_prestige = 0.0
	manual_clicks = 0
	star_shards = 0
	play_time = 0.0
	crystals = 0
	total_crystals_earned = 0
	shards_this_reincarnation = 0
	reincarnations = 0
	skills.clear()
	last_offline_earned = 0.0
	last_offline_seconds = 0.0
	_autosave_timer = 0.0
	_init_generators()
	_init_upgrades()
	_init_skills()

func start_slot(slot: int) -> void:
	## Load `slot` (creating a fresh colony if the file is empty) and begin play.
	current_slot = slot
	reset_state()
	# One-time migration: fold an old single-file save into slot 1.
	if slot == 1 and not FileAccess.file_exists(save_path(1)) and FileAccess.file_exists(LEGACY_SAVE_PATH):
		DirAccess.rename_absolute(LEGACY_SAVE_PATH, save_path(1))
	load_game()
	state_changed.emit()

func has_slot(slot: int) -> bool:
	return FileAccess.file_exists(save_path(slot))

func slot_summary(slot: int) -> Dictionary:
	## Read a slot's headline stats without disturbing current state.
	if not has_slot(slot):
		return {"exists": false}
	var f := FileAccess.open(save_path(slot), FileAccess.READ)
	if f == null:
		return {"exists": false}
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return {"exists": false}
	return {
		"exists": true,
		"ore": float(data.get("ore", 0.0)),
		"total_ore_earned": float(data.get("total_ore_earned", 0.0)),
		"star_shards": int(data.get("star_shards", 0)),
		"reincarnations": int(data.get("reincarnations", 0)),
		"play_time": float(data.get("play_time", 0.0)),
		"saved_at": int(data.get("saved_at", 0)),
	}

func delete_slot(slot: int) -> void:
	if FileAccess.file_exists(save_path(slot)):
		DirAccess.remove_absolute(save_path(slot))
	if slot == current_slot:
		current_slot = 0

func save_game() -> void:
	if current_slot == 0:
		return
	last_saved_unix = int(Time.get_unix_time_from_system())
	var f := FileAccess.open(save_path(current_slot), FileAccess.WRITE)
	if f == null:
		push_error("Stellar Forge: could not open save file for writing.")
		return
	f.store_string(JSON.stringify(to_dict()))
	f.close()

func load_game() -> void:
	if current_slot == 0 or not FileAccess.file_exists(save_path(current_slot)):
		return
	var f := FileAccess.open(save_path(current_slot), FileAccess.READ)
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
	crystals = int(data.get("crystals", 0))
	total_crystals_earned = int(data.get("total_crystals_earned", 0))
	shards_this_reincarnation = int(data.get("shards_this_reincarnation", 0))
	reincarnations = int(data.get("reincarnations", 0))
	var saved_skills = data.get("skills", {})
	for def in SKILL_DEFS:
		skills[def.id] = int(saved_skills.get(def.id, 0))
	_apply_offline_progress(int(data.get("saved_at", 0)))

func _apply_offline_progress(saved_at: int) -> void:
	if saved_at <= 0:
		return
	var now := int(Time.get_unix_time_from_system())
	var elapsed: float = clamp(float(now - saved_at), 0.0, MAX_OFFLINE_SECONDS)
	if elapsed <= 0.0:
		return
	var earned := ore_per_second() * elapsed * (1.0 + skill_effect("offline"))
	if earned > 0.0:
		_add_ore(earned)
		last_offline_earned = earned
		last_offline_seconds = elapsed

var last_offline_earned: float = 0.0
var last_offline_seconds: float = 0.0

func wipe_save() -> void:
	## Reset the CURRENT slot to a fresh colony (keeps the slot occupied).
	if current_slot != 0 and FileAccess.file_exists(save_path(current_slot)):
		DirAccess.remove_absolute(save_path(current_slot))
	reset_state()
	save_game()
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
