extends RefCounted
## Tests for food that rots, stack by stack.

const T := preload("res://tests/test_framework.gd")
const Spoilage := preload("res://scripts/core/spoilage.gd")


static func run_all() -> void:
	_test_times()
	_test_stacks()


static func _test_times() -> void:
	T.suite("spoilage")
	T.ok(Spoilage.can_spoil("raw_meat") and Spoilage.can_spoil("berry"), "meat and berries rot")
	T.ok(not Spoilage.can_spoil("water") and not Spoilage.can_spoil("bandage"), "water and bandages do not")
	T.ok(Spoilage.spoil_seconds_for("cooked_meat") > Spoilage.spoil_seconds_for("raw_meat"),
			"cooked meat keeps longer than raw meat")
	var seconds := Spoilage.spoil_seconds_for("raw_meat")
	T.ok(not Spoilage.is_spoiled("raw_meat", seconds - 1.0), "fresh before the time")
	T.ok(Spoilage.is_spoiled("raw_meat", seconds), "spoiled after the time")
	T.ok(not Spoilage.is_spoiled("wood", 1e9), "wood never rots")
	T.eq(Spoilage.penalty("raw_meat", 1.0), 0.0, "no penalty while it is fresh")
	T.eq(Spoilage.penalty("raw_meat", seconds), 15.0, "spoiled raw meat costs health")
	T.ok(Spoilage.PENALTY["cooked_meat"] > Spoilage.PENALTY["raw_meat"], "spoiled cooked meat hurts more")


static func _test_stacks() -> void:
	T.suite("stacks of food")
	var before := SlotInventory.clock
	SlotInventory.clock = 0.0
	var bag := SlotInventory.new(8, GameItems.registry(), 3)
	bag.add("raw_meat", 2)
	SlotInventory.clock = 100.0
	bag.add("raw_meat", 2)
	T.eq(bag.items.size(), 1, "fresh meat joins fresh meat")
	T.eq(bag.age(0), 50.0, "the stack is as old as its meat on average")
	SlotInventory.clock = 1000.0
	T.ok(bag.is_spoiled(0), "it rots")
	bag.add("raw_meat", 3)
	T.eq(bag.items.size(), 2, "fresh meat keeps away from rotten meat")
	T.ok(bag.is_spoiled(0) and not bag.is_spoiled(1), "and stays fresh")
	T.eq(bag.move(1, bag, 0), 3, "dragged onto it")
	T.ok(not bag.is_spoiled(0) and bag.is_spoiled(1), "they only swap")

	var box := SlotInventory.new(4, GameItems.registry())
	bag.send(1, box)
	T.ok(box.is_spoiled(0), "a box does not make it fresh")
	box.send(0, bag)
	T.ok(bag.items.size() == 2 and bag.is_spoiled(1), "nor does taking it out again")
	bag.move(0, bag, 4)
	bag.move(1, bag, 5)
	bag.sort()
	T.eq(bag.items.size(), 2, "sorting does not mix them")
	T.eq(bag.count("raw_meat"), 7, "and loses nothing")
	var copy := SlotInventory.new(8, GameItems.registry(), 3)
	copy.load_array(JSON.parse_string(JSON.stringify(bag.to_array())))
	T.ok(copy.items.any(func(i: Dictionary) -> bool: return copy.is_spoiled(i["slot"])), "a save keeps the age")

	# A craft asks first whether the result fits.
	var full := SlotInventory.new(1, GameItems.registry())
	full.add("raw_meat", 1)
	SlotInventory.clock = 9000.0
	T.eq(full.room_for("raw_meat"), 0, "a rotten stack is no room for fresh meat")
	T.eq(full.add("raw_meat", 1), 0, "so nothing is added")
	SlotInventory.clock = before
