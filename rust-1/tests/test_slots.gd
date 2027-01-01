extends RefCounted
## The bag with places: stacks, belt, moving, splitting, old saves.

const T := preload("res://tests/test_framework.gd")
const Items := preload("res://scripts/core/items.gd")


static func _bag(slots := 10) -> SlotInventory:
	return SlotInventory.new(slots, Items.registry(), 3)


static func run_all() -> void:
	T.suite("slots and belt")
	var b := _bag()
	b.add("wood", 2500)
	T.eq(b.items.size(), 3, "2500 wood needs three slots")
	T.eq(b.count("wood"), 2500, "the stacks are counted together")
	T.eq(b.find("wood"), 3, "materials start behind the belt")
	b.add("stone_hatchet")
	T.eq(b.find("stone_hatchet"), 0, "a tool goes to the belt")
	T.eq(b.remove("wood", 700), 700, "taking spans several stacks")
	T.eq(b.items.size(), 3, "an empty stack is gone")
	T.eq(b.count("wood"), 1800, "the rest stays")
	T.eq(b.add("gold", 1), 0, "an unknown item is refused")

	# Moving: empty slot, same item, another item, half a stack.
	T.eq(b.move(0, b, 2), 1, "a stack moves to an empty slot")
	T.eq(b.find("stone_hatchet"), 2, "and stays there")
	T.eq(b.move(2, b, 3), 1, "two items swap")
	T.eq(b.at(2)["id"], "wood", "the wood is on the belt now")
	T.eq(b.count("wood") + b.count("stone_hatchet"), 1801, "nothing is lost by swapping")
	T.eq(b.move(2, b, 3, 10), 0, "half a stack can not swap")
	T.eq(b.move(2, b, 2), 0, "onto itself is nothing")
	T.eq(b.move(2, b, 99), 0, "there is no slot 99")
	T.eq(b.split(2), 500, "a stack is split in half")
	T.eq(b.count("wood"), 1800, "splitting keeps the amount")
	b.sort()
	T.eq(b.at(3)["id"], "wood", "sorting starts behind the belt")
	T.eq(b.at(2)["count"], 500, "and leaves the belt alone")
	T.eq(b.count("wood"), 1800, "sorting loses nothing")

	# A box: what does not fit stays behind.
	var box := SlotInventory.new(1, Items.registry())
	box.add("wood", 900)
	T.eq(b.send(2, box), 100, "only what fits goes into the box")
	T.eq(b.count("wood") + box.count("wood"), 2700, "the rest stays in the bag")
	T.eq(box.room_for("stone"), 0, "a full box has no room")
	T.ok(not box.can_accept("wood", 1), "not even for the same item")

	# Saving, and a save from before the slots.
	var again := _bag()
	again.load_array(JSON.parse_string(JSON.stringify(b.to_array())))
	T.eq(again.to_array().hash(), b.to_array().hash(), "every stack comes back to its slot")
	again.load_array([{"id": "wood", "count": 640}, {"id": "stone_hatchet", "count": 1}, {"id": "gold", "count": 5}, 7, {"id": "stone", "count": 20, "slot": 400}])
	T.eq([again.count("wood"), again.count("stone_hatchet"), again.count("stone")], [640, 1, 20], "an old save keeps its items")
	T.eq(again.find("stone_hatchet"), 0, "and its tool is on the belt")
	again.load_array([{"id": "wood", "count": 5, "slot": 4}, {"id": "stone", "count": 6, "slot": 4}])
	T.eq([again.count("wood"), again.count("stone")], [5, 6], "two stacks in one slot are both kept")
