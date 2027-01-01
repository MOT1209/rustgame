extends RefCounted
## Loot, weather, clothes and goals.

const T := preload("res://tests/test_framework.gd")
const Items := preload("res://scripts/core/items.gd")
const Crafting := preload("res://scripts/core/crafting.gd")


static func run_all() -> void:
	T.suite("loot and places")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var unknown := []
	for table in LootTables.TABLES:
		for part in ["always", "maybe"]:
			for entry in LootTables.TABLES[table][part]:
				if not Items.is_known_item(entry[0]):
					unknown.append(entry[0])
	T.eq(unknown, [], "every loot item exists")
	var ids := func(list: Array) -> Array: return list.map(func(e: Dictionary) -> String: return e["id"])
	for i in 20:
		if not "green_card" in ids.call(LootTables.roll("station", rng)) or not "blue_card" in ids.call(LootTables.roll("relay", rng)):
			T.ok(false, "the chain of cards never breaks")
	T.ok("hqm" in ids.call(LootTables.roll("best", rng)), "the laboratory has the good metal")

	# Everything in a recipe can be found or made.
	var sources := {"wood": 1, "stone": 1, "iron": 1, "sulfur": 1, "cloth": 1, "frag": 1, "hqm": 1, "leather": 1, "lgf": 1, "scrap": 1}
	for table in LootTables.TABLES.values():
		for entry in table["always"] + table["maybe"]:
			sources[entry[0]] = 1
	var missing := {}
	for recipe in Crafting.all_recipes().values():
		for id in Crafting.ingredients_of(recipe):
			if not sources.has(id) and not Crafting.all_recipes().has(id):
				missing[id] = true
	T.eq(missing.keys(), [], "nothing is impossible to make")

	T.suite("weather")
	var w := WeatherState.new()
	T.eq(w.rain(), 0.0, "it starts dry")
	T.ok(not w.advance(10.0, rng), "it does not change at once")
	var seen := {}
	for i in 400:
		w.advance(1000.0, rng)
		seen[w.id] = true
	T.eq(seen.size(), 5, "all five kinds come up")
	w.load_data({"id": "rain", "left": 50})
	T.ok(w.id == "rain" and w.rain() > 0.0, "rain is saved")
	w.load_data({"id": "frogs"})
	T.eq(w.id, "rain", "nonsense is ignored")

	T.suite("clothes")
	var hide := ClothingRules.protection(["wolf_hood", "hide_vest", "hide_pants", "leather_gloves", "leather_boots"])
	T.ok(hide["cold"] > 0.4 and hide["hit"] > 0.2, "hide is warm")
	T.ok(ClothingRules.protection(["metal_mask", "metal_plate", "hide_vest"])["hit"] > 0.4, "metal is hard")
	T.ok(ClothingRules.protection(["hazmat"])["rad"] > 0.8, "the suit keeps the radiation out")
	var wear := ClothingRules.Wear.new()
	T.eq([wear.add("cloth_cap"), wear.add("wood"), wear.add("cloth_cap")], [1, 0, 0], "only clothes, one of each place")
	T.eq(wear.at(0)["id"], "cloth_cap", "the cap is on the head")
	for id in ClothingRules.ITEMS:
		if not Items.is_known_item(id) or ClothingRules.slot_of(id) < 0:
			T.ok(false, "%s is an item with a place" % id)

	T.suite("goals")
	var facts := {"wood": 0, "stone": 0, "frag": 0, "hqm": 0, "hand": "", "kinds": {}, "pieces": {}, "home": false, "kills": 0, "worn": 0, "green": false, "blue": false}
	for i in QuestList.GOALS.size():
		if QuestList.is_done(i, facts):
			T.ok(false, "goal %d is not done at the start" % i)
	facts = {"wood": 500, "stone": 500, "frag": 500, "hqm": 50, "hand": "stone_hatchet", "kinds": {"Bonfire": 1, "furnace": 1, "workbench": 1, "workbench2": 1},
			"pieces": {"foundation": 1, "wall": 3, "door": 1, "roof": 1}, "home": true, "kills": 1, "worn": 3, "green": true, "blue": true}
	for i in QuestList.GOALS.size():
		if not QuestList.is_done(i, facts):
			T.ok(false, "goal %d can be reached" % i)
	T.ok(true, "every goal can be reached")
