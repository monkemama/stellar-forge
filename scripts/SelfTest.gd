extends SceneTree
## Headless sanity test: run with
##   godot --headless --script res://scripts/SelfTest.gd
## Exits non-zero if any assertion fails.

var failures := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok: ", msg)
	else:
		failures += 1
		printerr("FAIL: ", msg)

func _init() -> void:
	var g = load("res://scripts/Game.gd").new()
	get_root().add_child(g)
	# Prevent it from loading any real save.
	g.set_process(false)
	g._init_generators()
	g._init_upgrades()
	g._init_skills()
	# Start from a clean slate independent of any prior save file.
	g.ore = 0.0
	g.total_ore_earned = 0.0
	g.ore_this_prestige = 0.0
	g.manual_clicks = 0
	g.star_shards = 0
	g.crystals = 0
	g.total_crystals_earned = 0
	g.shards_this_reincarnation = 0
	g.reincarnations = 0
	for def in g.SKILL_DEFS:
		g.skills[def.id] = 0

	# Formatting
	check(g.fmt(999.0) == "999", "fmt(999)=999")
	check(g.fmt(1500.0) == "1.50K", "fmt(1500)=1.50K")
	check(g.fmt(2500000.0) == "2.50M", "fmt(2.5M)")

	# Click power baseline
	check(abs(g.click_power() - 1.0) < 0.001, "base click power = 1")

	# Mining adds ore
	g.do_click()
	check(g.ore >= 1.0, "click adds ore")
	check(g.manual_clicks == 1, "click counted")

	# Buy a generator once we have funds
	g.ore = 1000.0
	var cost0 = g.generator_cost(0)
	check(g.buy_generator(0), "buy drone succeeds")
	check(g.generators[0].count == 1, "drone count = 1")
	check(g.generator_cost(0) > cost0, "cost grows after purchase")
	check(g.ore_per_second() > 0.0, "ops positive after buying drone")

	# Cost scaling
	g.ore = 1.0e12
	for i in range(10):
		g.buy_generator(0)
	check(g.generators[0].count == 11, "bought 10 more drones")

	# Upgrade unlock + effect
	check(g.upgrade_unlocked(3), "Drone Swarm AI unlocked at 10+ drones")
	var ops_before = g.ore_per_second()
	g.ore = 1.0e12
	check(g.buy_upgrade(3), "buy drone AI")
	check(g.ore_per_second() > ops_before, "drone AI increases ops")

	# Click multiplier upgrade
	var cp_before = g.click_power()
	g.ore = 1.0e12
	check(g.buy_upgrade(0), "buy gloves")
	check(g.click_power() > cp_before, "gloves increase click power")

	# Prestige
	g.ore_this_prestige = 4.0e9
	check(g.pending_shards() == 2, "pending shards = floor(sqrt(4e9/1e9)) = 2")
	var gained = g.prestige()
	check(gained == 2, "prestige grants 2 shards")
	check(g.star_shards == 2, "shards persisted")
	check(g.generators[0].count == 0, "generators reset after prestige")
	check(g.global_multiplier() > 1.0, "global multiplier boosted by shards")

	# Skill tree: unlock gating + effects
	g.crystals = 100
	check(g.skill_unlocked("ore_affinity"), "root skill unlocked")
	check(not g.skill_unlocked("shard_attune"), "shard_attune locked until ore_affinity Lv3")
	var prod_before = g.global_multiplier()
	check(g.buy_skill("ore_affinity"), "buy ore_affinity")
	check(g.skill_level("ore_affinity") == 1, "ore_affinity now level 1")
	check(g.global_multiplier() > prod_before, "ore_affinity boosts production")
	g.buy_skill("ore_affinity")
	g.buy_skill("ore_affinity")
	check(g.skill_unlocked("shard_attune"), "shard_attune unlocks at ore_affinity Lv3")
	var cp2 = g.click_power()
	check(g.buy_skill("master_miner"), "buy master_miner")
	check(g.click_power() > cp2, "master_miner boosts click power")
	var cost_full = g.GENERATOR_DEFS[0].base_cost
	g.skills["bulk_discount"] = 1
	check(g.generator_cost(0) < cost_full, "bulk discount lowers generator cost")

	# Reincarnation (layer 2)
	g.skills["bulk_discount"] = 0
	g.star_shards = 20
	g.shards_this_reincarnation = 20
	check(g.pending_crystals() == 2, "pending crystals = floor(sqrt(20/5)) = 2")
	var lvl_keep = g.skill_level("ore_affinity")
	var cgained = g.reincarnate()
	check(cgained == 2, "reincarnate grants 2 crystals")
	check(g.star_shards == 0, "star shards reset on reincarnate")
	check(g.shards_this_reincarnation == 0, "shard-this-life counter reset")
	check(g.reincarnations == 1, "reincarnation counted")
	check(g.skill_level("ore_affinity") == lvl_keep, "skills kept through reincarnation")

	# Arcade / minigame rewards
	check(g.arcade_unlocked(), "arcade unlocked after first reincarnation")
	var power_before: float = g.arcade_power()
	g.reincarnations = 3
	check(g.arcade_power() > power_before, "arcade rewards scale with reincarnations")
	check(g.arcade_ore_reward(1.0) > 0.0, "arcade ore reward is positive")
	var ore_before: float = g.ore
	g.grant_ore(500.0)
	check(g.ore == ore_before + 500.0, "grant_ore adds ore")
	var crys_before: int = g.crystals
	g.grant_crystals(3)
	check(g.crystals == crys_before + 3, "grant_crystals adds crystals")
	g.reincarnations = 1

	# Save / load round trip (slot 2, to avoid clobbering real saves)
	g.current_slot = 2
	g.delete_slot(2)
	g.current_slot = 2
	g.star_shards = 5
	g.ore = 12345.0
	g.generators[1].count = 3
	g.crystals = 7
	g.skills["master_miner"] = 4
	g.save_game()
	check(g.has_slot(2), "slot 2 file created on save")
	var g2 = load("res://scripts/Game.gd").new()
	get_root().add_child(g2)
	g2.set_process(false)
	g2._init_generators()
	g2._init_upgrades()
	g2._init_skills()
	g2.current_slot = 2
	g2.load_game()
	check(g2.star_shards == 5, "loaded shards")
	check(g2.generators[1].count == 3, "loaded generator counts")
	check(g2.crystals == 7, "loaded crystals")
	check(g2.skill_level("master_miner") == 4, "loaded skill levels")
	check(g2.reincarnations == 1, "loaded reincarnation count")

	# Slot summary + delete
	var summ = g2.slot_summary(2)
	check(summ.exists and summ.star_shards == 5, "slot summary reports shards")
	check(g2.slot_summary(3).exists == false, "empty slot summary reports absent")
	g2.delete_slot(2)
	check(not g2.has_slot(2), "delete_slot removes the file")

	if failures == 0:
		print("ALL TESTS PASSED")
		quit(0)
	else:
		printerr(failures, " TEST(S) FAILED")
		quit(1)
