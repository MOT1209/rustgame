extends RefCounted
## Tools that wear out, furnace, campfire and recycler.

const T := preload("res://tests/test_framework.gd")
const Items := preload("res://scripts/core/items.gd")


static func run_all() -> void:
	T.suite("tools and ovens")
	T.eq(ToolRules.power("Axe", "stone_hatchet"), 2, "the right tool doubles")
	T.eq(ToolRules.power("Axe", "metal_hatchet"), 3, "metal triples")
	T.eq(ToolRules.power("Axe", "stone_pickaxe"), 1, "the wrong tool does nothing")
	T.eq(ToolRules.condition({"id": "stone_hatchet", "wear": 75}), 0.5, "half worn")
	T.eq(ToolRules.repair_cost({"id": "stone_hatchet", "wear": 75}, {"wood": 200}), {"wood": 30}, "repairs are cheap")
	T.eq(ToolRules.repair_cost({"id": "stone_hatchet"}, {"wood": 200}), {}, "a new tool needs none")

	var bag := SlotInventory.new(12, Items.registry(), 3)
	bag.add("stone_hatchet", 2)
	T.eq(bag.items.size(), 2, "tools do not stack")
	bag.at(0)["wear"] = 40
	bag.move(0, bag, 8)
	T.eq(bag.at(8)["wear"], 40, "the wear moves with the tool")
	bag.sort()
	T.eq(bag.at(3).get("wear", 0), 40, "sorting keeps it")
	var box := SlotInventory.new(4, Items.registry())
	bag.send(3, box)
	T.eq(box.at(0).get("wear", 0), 40, "a box keeps it")
	var again := SlotInventory.new(4, Items.registry())
	again.load_array(JSON.parse_string(JSON.stringify(box.to_array())))
	T.eq(again.at(0).get("wear", 0), 40, "a save keeps it")

	var oven := SlotInventory.new(3, Items.registry())
	oven.add("iron", 7)
	oven.add("wood", 1)
	var state := OvenRules.start()
	T.ok(OvenRules.can_light(oven, state, "furnace"), "with wood it can burn")
	state["lit"] = true
	OvenRules.advance(oven, state, "furnace", 60.0)
	T.ok(not state["lit"], "it goes out without wood")
	T.eq(oven.count("iron") + oven.count("frag"), 7, "no metal is lost")
	oven.add("wood", 50)
	state["lit"] = true
	OvenRules.advance(oven, state, "furnace", 7.0)
	T.eq(oven.count("frag"), 7, "7 ore becomes 7 metal")

	# No room for the result: the work waits.
	var full := SlotInventory.new(2, Items.registry())
	full.add("iron", 600)
	OvenRules.advance(full, {"lit": true, "fuel": 99.0, "work": 0.0}, "furnace", 20.0)
	T.eq(full.count("iron"), 600, "a full furnace loses nothing")

	T.eq(OvenRules.recycled("wooden_door"), {"wood": 150}, "the recycler gives back half")
	T.ok(OvenRules.recycled("gear_comp").has("scrap"), "gears become scrap")
	T.ok(OvenRules.recycled("wood").is_empty(), "wood stays wood")
	var bin := SlotInventory.new(6, Items.registry())
	bin.add("gear_comp", 2)
	var run := {"lit": true, "fuel": 0.0, "work": 0.0}
	OvenRules.advance(bin, run, "recycler", 30.0)
	T.eq([bin.count("gear_comp"), bin.count("scrap"), run["lit"]], [0, 16, false], "it stops when it is empty")
