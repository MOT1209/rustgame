extends RefCounted
## Tests for the Phase 2 systems in Godot: animal combat, smelting and food
## spoilage (ports of js/world/animals.ts, js/world/smelting.js and
## js/inventory/spoilage.js).

const T := preload("res://tests/test_framework.gd")
const Animals := preload("res://scripts/core/animals.gd")
const Smelt := preload("res://scripts/core/smelting.gd")
const Spoilage := preload("res://scripts/core/spoilage.gd")


static func run_all() -> void:
	_test_animals()
	_test_smelting()
	_test_spoilage()


static func _test_animals() -> void:
	T.suite("animals")

	# A wolf drops exactly one bandage (the PRD acceptance item).
	var wolf_def: Dictionary = Animals.TYPES[Animals.Type.WOLF]
	T.eq(int((wolf_def["loot"] as Dictionary)["bandage"]), 1, "a wolf drops one bandage")

	# Stone tools hit harder than fists.
	T.ok(Animals.tool_damage("stone_hatchet") > Animals.tool_damage(""),
			"a stone tool hits harder than bare hands")
	T.eq(Animals.tool_damage("stone_pickaxe"), Animals.tool_damage("stone_hatchet"),
			"a pickaxe is a stone tool too")
	T.eq(Animals.tool_damage(""), Animals.FIST_DAMAGE, "bare hands do the minimum")

	# A wolf dies in 3 hits with a stone tool.
	var wolf := Animals.Animal.new(Animals.Type.WOLF)
	var hits := 0
	while not wolf.is_dead() and hits < 50:
		wolf.take_damage(Animals.tool_damage("stone_hatchet"))
		hits += 1
	T.eq(hits, 3, "a wolf dies in 3 hits with a stone tool")
	T.ok(wolf.is_dead(), "the wolf is dead")

	# Bare hands can still win, but need far more hits.
	var bare := Animals.Animal.new(Animals.Type.WOLF)
	hits = 0
	while not bare.is_dead() and hits < 50:
		bare.take_damage(Animals.tool_damage(""))
		hits += 1
	T.ok(bare.is_dead(), "bare hands can still win")
	T.ok(hits > 3, "but it takes many more hits")

	# A corpse can be looted exactly once.
	var corpse := Animals.Animal.new(Animals.Type.WOLF)
	var loot: Dictionary = corpse.loot_once()
	T.eq(int(loot.get("bandage", 0)), 1, "the corpse has a bandage")
	T.eq(int(loot.get("raw_meat", 0)), 2, "the corpse has raw meat")
	T.eq(corpse.loot_once().size(), 0, "a corpse can only be looted once")

	# The health never goes below zero and a dead animal takes no damage.
	var tough := Animals.Animal.new(Animals.Type.BEAR)
	T.eq(tough.take_damage(9999.0), float(tough.max_health), "the damage is clamped")
	T.eq(tough.take_damage(10.0), 0.0, "a dead animal takes no damage")


static func _test_smelting() -> void:
	T.suite("smelting")

	var recipe := Smelt.get_recipe("iron")
	T.eq(String(recipe["output"]), "frag", "iron becomes metal fragments")
	T.eq(int(recipe["fuel_count"]), 2, "the smelt needs fuel")
	T.ok(Smelt.get_recipe("gold").is_empty(), "an unknown recipe is empty")

	# can_smelt needs the ore AND the fuel.
	var counts := {"iron": 1}
	T.ok(not Smelt.can_smelt("iron", func(id: String): return int(counts.get(id, 0))), "no fuel, no smelt")
	counts["wood"] = 2
	T.ok(Smelt.can_smelt("iron", func(id: String): return int(counts.get(id, 0))), "ore and fuel is enough")
	T.ok(not Smelt.can_smelt("gold", func(id: String): return int(counts.get(id, 0))), "an unknown recipe cannot smelt")

	# The session runs on the caller's clock.
	var session := Smelt.Session.new("iron", 1000)
	T.approx(session.progress01(1000), 0.0, "the smelt starts at zero", 0.001)
	T.approx(session.progress01(5000), 0.5, "the smelt is half way", 0.001)
	T.ok(session.is_done(9000), "the smelt is done after its time")
	T.ok(not session.is_done(8999), "not one millisecond early")

	# The result is taken exactly once.
	var result: Dictionary = session.collect(9000)
	T.eq(String(result.get("output", "")), "frag", "the smelt yields the fragments")
	T.eq(int(result.get("count", 0)), 1, "one fragment")
	T.eq(session.collect(10000).size(), 0, "a smelt yields only once")


static func _test_spoilage() -> void:
	T.suite("spoilage")

	# Meat and berries rot, everything else does not.
	T.ok(Spoilage.spoil_seconds_for("raw_meat") > 0.0, "raw meat rots")
	T.ok(Spoilage.spoil_seconds_for("cooked_meat") > 0.0, "cooked meat rots")
	T.ok(Spoilage.spoil_seconds_for("berry") > 0.0, "berries rot")
	T.eq(Spoilage.spoil_seconds_for("water"), 0.0, "water never spoils")
	T.eq(Spoilage.spoil_seconds_for("bandage"), 0.0, "a bandage never spoils")
	T.ok(Spoilage.spoil_seconds_for("cooked_meat") > Spoilage.spoil_seconds_for("raw_meat"),
			"cooked meat keeps longer than raw meat")

	# The clock starts when the item is picked up and is not reset by more.
	var clock := {}
	Spoilage.start_spoiling("raw_meat", clock, 1000)
	T.eq(int(clock.get("raw_meat", 0)), 1000, "the clock starts")
	Spoilage.start_spoiling("raw_meat", clock, 5000)
	T.eq(int(clock.get("raw_meat", 0)), 1000, "the clock is not reset")
	Spoilage.start_spoiling("wood", clock, 5000)
	T.ok(not clock.has("wood"), "wood never rots")

	# Spoiled after its time, fresh before it.
	var seconds := Spoilage.spoil_seconds_for("raw_meat")
	T.ok(not Spoilage.is_spoiled("raw_meat", clock, int((seconds - 1) * 1000) + 1000), "fresh before the time")
	T.ok(Spoilage.is_spoiled("raw_meat", clock, int(seconds * 1000) + 1000), "spoiled after the time")

	# The penalty only applies once it is spoiled.
	T.eq(Spoilage.penalty("raw_meat", clock, 1000), 0.0, "no penalty while it is fresh")
	T.eq(Spoilage.penalty("raw_meat", clock, int(seconds * 1000) + 1000), 15.0, "spoiled raw meat costs health")
	T.ok(Spoilage.PENALTY["cooked_meat"] > Spoilage.PENALTY["raw_meat"],
			"spoiled cooked meat hurts more")

	# The list of what is spoiled, and the pruning of what is gone.
	var ids := Spoilage.spoiled_ids({"raw_meat": 0, "berry": 999999999}, int(seconds * 1000))
	T.ok(ids.has("raw_meat"), "the spoiled item is listed")
	T.ok(not ids.has("berry"), "the fresh item is not listed")

	var clock2 := {"raw_meat": 1, "berry": 2}
	Spoilage.prune(clock2, ["raw_meat"])
	T.ok(clock2.has("raw_meat"), "the kept clock stays")
	T.ok(not clock2.has("berry"), "the clock of a gone item is dropped")
