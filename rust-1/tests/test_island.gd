extends RefCounted
## Tests for creatures, weapons, clothes, fixtures and what fires and furnaces make.

const T := preload("res://tests/test_framework.gd")


static func run_all() -> void:
	_test_fights()
	_test_clothes()
	_test_data()
	_test_processor()


static func _hits_to_kill(kind: String, weapon: String) -> int:
	return ceili(Creatures.TYPES[kind]["health"] / Weapons.melee(weapon)["damage"])


static func _test_fights() -> void:
	T.suite("fights")
	T.eq(_hits_to_kill("wolf", "stone_hatchet"), 3, "a wolf dies in 3 hits with a stone tool")
	T.eq(_hits_to_kill("wolf", "spear"), 2, "and in 2 with a spear")
	T.ok(_hits_to_kill("wolf", "") >= 10, "bare hands take long")
	T.ok(Weapons.melee("sword")["damage"] > Weapons.melee("spear")["damage"], "iron beats wood")
	T.eq(Weapons.melee("bandage"), Weapons.melee(""), "anything else hits like a fist")
	for kind in Creatures.TYPES:
		var def: Dictionary = Creatures.TYPES[kind]
		if def["mood"] != "shy":
			T.ok(def["windup"] >= 0.4, "%s warns before it hits" % kind)
			T.ok(def["damage"] < 50.0, "%s does not kill in two hits" % kind)
			T.ok(def["run"] < 8.0, "one can run away from %s" % kind)
	T.eq(Weapons.draw_strength(0.0, 0.6), 0.25, "a bow that was hardly drawn is weak")
	T.eq(Weapons.draw_strength(2.0, 0.6), 1.0, "and never more than full")
	T.eq(Weapons.gather_power("Axe", "iron_axe"), 3, "the iron axe gives three times the wood")
	T.eq(Weapons.gather_power("Pickaxe", "iron_axe"), 1, "but nothing extra from stone")
	T.ok(Creatures.night_pack(1, "normal") <= 2, "the first night is mild")
	T.ok(Creatures.night_pack(30, "hard") <= 5, "and no night is endless")
	T.ok(Creatures.night_pack(4, "easy") < Creatures.night_pack(4, "hard"), "the difficulty counts")
	T.eq(Creatures.raid_size(2, "normal"), 0, "no raid before day 3")
	T.ok(Creatures.raid_size(3, "normal") >= 1, "a raid on day 3")


static func _test_clothes() -> void:
	T.suite("clothes")
	T.eq(Clothing.soften(100.0, "", false), 100.0, "bare skin stops nothing")
	T.approx(Clothing.soften(100.0, "metal_armor", false), 55.0, "metal stops 45 %", 0.001)
	T.approx(Clothing.soften(100.0, "", true), 40.0, "the shield stops 60 %", 0.001)
	T.eq(Clothing.part_of("shield"), "shield", "a shield goes on the arm")
	T.eq(Clothing.part_of("wood"), "", "wood can not be worn")


## Everything the game mentions must really exist.
static func _test_data() -> void:
	T.suite("island data")
	var items := GameItems.registry()
	var seed_items := GameItems.read_rows([GameItems.ITEMS_PATHS[0]], "items").map(func(i: Dictionary) -> String: return i["id"])
	for entry in GameItems.read_rows([GameItems.ITEMS_PATHS[1]], "items"):
		T.ok(not entry["id"] in seed_items, "%s is not defined twice" % entry["id"])
	for recipe in CraftingSystem.all_recipes().values():
		for id in CraftingSystem.ingredients_of(recipe).keys() + [recipe["result"]["itemId"]]:
			T.ok(items.has(id), "recipe %s knows %s" % [recipe["id"], id])
		T.ok(CraftingSystem.station_of(recipe) in ["", "Workbench", "Anvil"], "recipe %s has a real bench" % recipe["id"])
	for kind in Creatures.TYPES:
		for id in Creatures.TYPES[kind]["loot"]:
			T.ok(items.has(id), "%s drops %s" % [kind, id])
	for id in Fixtures.ALL:
		var def: Dictionary = Fixtures.ALL[id]
		T.ok(items.has(id) or id == "tent", "%s is an item" % id)
		T.eq(Fixtures.item_of(def["kind"]), id, "%s has its own name in a save" % id)
		for recipe in def.get("makes", []):
			for item in recipe["in"].keys() + recipe["out"].keys():
				T.ok(items.has(item), "%s makes things from %s" % [id, item])
	for deal in Trade.DEALS:
		for id in deal[0].keys() + deal[1].keys():
			T.ok(items.has(id), "the trader knows %s" % id)
	for id in Weapons.MELEE.keys() + Weapons.RANGED.keys() + Clothing.SUITS.keys():
		T.ok(id.is_empty() or items.has(id), "%s is an item" % id)


static func _test_processor() -> void:
	T.suite("fires and furnaces")
	var store := SlotInventory.new(6, GameItems.registry())
	var furnace := Processor.new(store, Fixtures.ALL["furnace"]["makes"])
	furnace.tick(100.0)
	T.ok(store.items.is_empty(), "nothing comes from nothing")
	store.add("iron", 25)
	furnace.tick(100.0)
	T.eq(store.count("frag"), 0, "ore needs wood")
	store.add("wood", 100)
	furnace.tick(0.0)
	T.ok(not furnace.current.is_empty(), "now it burns")
	furnace.tick(4.0)
	T.approx(furnace.progress(), 0.5, "half way after 4 seconds", 0.001)
	furnace.tick(4.0)
	T.eq(store.count("frag"), 10, "ten at once")
	T.eq(store.count("wood"), 80, "two wood each")
	furnace.tick(8.0)
	furnace.tick(8.0)
	T.eq(store.count("frag"), 25, "the rest too")
	T.eq(store.count("iron"), 0, "all ore is used")
	store.add("iron", 5)
	furnace.tick(3.0)
	store.remove("iron", 5)
	furnace.tick(20.0)
	T.eq(store.count("frag"), 25, "ore that was taken out is not smelted")

	# A single piece of meat in a full fire: the meat makes room for itself.
	var small := SlotInventory.new(1, GameItems.registry())
	var fire := Processor.new(small, Fixtures.ALL["campfire"]["makes"])
	small.add("raw_meat", 1)
	fire.tick(0.0)
	fire.tick(8.0)
	T.eq(small.count("cooked_meat"), 1, "the last piece cooks in a full fire")

	var barrel := SlotInventory.new(3, GameItems.registry())
	var rain := Processor.new(barrel, Fixtures.ALL["rain_collector"]["makes"])
	rain.tick(0.0)
	rain.tick(18.0, true)
	T.eq(barrel.count("water"), 1, "rain fills it five times faster")
	for i in 40:
		rain.tick(90.0)
	T.eq(barrel.count("water"), 10, "it is full at ten")
