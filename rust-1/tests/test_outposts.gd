extends RefCounted
## Tests for tools that wear out, the crates of the outposts, and the looks.

const T := preload("res://tests/test_framework.gd")


static func run_all() -> void:
	_test_wear()
	_test_crates()
	_test_looks()


static func _test_wear() -> void:
	T.suite("tools wear out")
	for id in Weapons.LASTS:
		T.ok(GameItems.is_known_item(id), "%s exists" % id)
		T.ok(Weapons.MELEE.has(id) or Weapons.RANGED.has(id), "%s is a weapon or a tool" % id)
	T.eq(Weapons.condition({"id": "spear"}), 1.0, "a new spear is whole")
	T.eq(Weapons.condition({"id": "spear", "wear": 40}), 0.5, "half used")
	T.eq(Weapons.condition({"id": "spear", "wear": 500}), 0.0, "never below nothing")
	T.eq(Weapons.condition({"id": "rock", "wear": 500}), 1.0, "the stone lasts for ever")
	T.eq(Weapons.repair_cost({"id": "spear"}, {"wood": 300}), {}, "a new one needs no repair")
	T.eq(Weapons.repair_cost({"id": "spear", "wear": 40}, {"wood": 300}), {"wood": 45}, "a half used one costs a part")
	var bag := SlotInventory.new(8, GameItems.registry(), 3)
	bag.add("spear", 2)
	T.eq(bag.items.size(), 2, "tools do not stack")
	bag.at(0)["wear"] = 7
	bag.move(0, bag, 5)
	T.eq(bag.at(5).get("wear"), 7, "moving keeps the wear")
	bag.sort()
	T.eq(bag.items.filter(func(i: Dictionary) -> bool: return i.get("wear", 0) == 7).size(), 1, "sorting too")
	var box := SlotInventory.new(4, GameItems.registry())
	for item in bag.to_array():
		bag.send(item["slot"], box)
	T.eq(box.count("spear"), 2, "both go into a box")
	var back := SlotInventory.new(8, GameItems.registry(), 3)
	back.load_array(box.to_array())
	T.eq(back.items.filter(func(i: Dictionary) -> bool: return i.get("wear", 0) == 7).size(), 1, "and a save keeps it")
	back.load_array([{"id": "spear", "count": 3, "slot": 0}])
	T.eq(back.count("spear"), 3, "a stack from an older save is taken apart")


static func _test_crates() -> void:
	T.suite("crates")
	var rng := RandomNumberGenerator.new()
	var found := {}
	for kind in Outposts.PLACES:
		for entry in Outposts.PLACES[kind]["crates"]:
			T.ok(LootTables.TABLES.has(entry[0]), "there is loot for %s" % entry[0])
	for table in LootTables.TABLES:
		for i in 40:
			for item in LootTables.roll(table, rng):
				T.ok(GameItems.is_known_item(item["id"]) and item["count"] > 0, "%s is real loot" % item["id"])
				found[item["id"]] = true
	for id in ["green_card", "blue_card", "fuse", "hazmat_suit", "pistol", "pipe", "spring"]:
		T.ok(found.has(id), "%s can be found" % id)


static func _test_looks() -> void:
	T.suite("looks")
	T.eq(Looks.read(null), Looks.FIRST, "an old save has the first look")
	T.eq(Looks.read({"woman": true, "skin": 99, "hair": -3}), {"woman": true, "skin": 3, "hair": 0, "beard": true}, "nonsense is corrected")
	T.eq(Looks.person({"woman": true, "skin": 0, "hair": 0, "beard": true})["beard"], false, "a woman has no beard")
