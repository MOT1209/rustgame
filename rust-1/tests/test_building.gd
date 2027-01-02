extends RefCounted
## The building rules: slots, support, collapse, prices.

const T := preload("res://tests/test_framework.gd")
const Rules := preload("res://scripts/core/build_rules.gd")


static func _put(r: BuildRules, piece: String, cell: Vector2i, level := 0, side := 0) -> bool:
	var e := Rules.entry(piece, cell, level, side, 1.0)
	if not r.is_allowed(e):
		return false
	r.add(e)
	return true


static func run_all() -> void:
	T.suite("building rules")
	var o := Vector2i.ZERO
	var r := Rules.new()
	T.ok(not _put(r, "wall", o), "a wall needs a foundation")
	T.ok(not _put(r, "cupboard", o), "a cupboard needs a foundation")
	T.ok(_put(r, "foundation", o), "a foundation stands on the ground")
	T.ok(not _put(r, "foundation", o), "one foundation per cell")
	T.eq(r.options("wall").size(), 4, "four walls fit around one foundation")
	T.ok(_put(r, "wall", o, 0, 0), "a wall on the foundation")
	T.ok(not _put(r, "window", Vector2i(0, 1), 0, 2), "the same edge from the other side is taken")
	T.eq(r.options("door").size(), 4, "three edges are left, or on top of the wall")
	T.eq(r.options("floor").size(), 2, "a wall carries a floor on either side")
	T.ok(not _put(r, "floor", Vector2i(3, 3), 1), "no floor in the air")
	T.ok(_put(r, "floor", o, 1), "an upper floor on the wall")
	T.ok(_put(r, "floor", Vector2i(1, 0), 1), "a floor may reach one cell further")
	T.ok(not _put(r, "floor", Vector2i(2, 0), 1), "but not two")
	T.ok(not _put(r, "stairs", o), "no stairs under a closed ceiling")
	T.ok(_put(r, "wall", o, 1, 1), "a wall on the upper floor")
	T.ok(_put(r, "roof", o, 2), "a roof on the upper wall")
	T.eq(r.slots.size(), 6, "six pieces stand")
	r.remove(Rules.entry("wall", o, 0, 0, 1.0)["key"])
	T.eq(r.collapse().size(), 4, "without the wall everything above falls")
	T.eq(r.slots.size(), 1, "only the foundation stays")
	T.ok(_put(r, "stairs", o), "stairs under the open sky")
	T.ok(not _put(r, "floor", o, 1), "no floor over the stairs")
	T.ok(is_equal_approx(r.neighbour_base(Vector2i(1, 0)), 1.0), "the next foundation gets the same height")
	for step: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		T.ok(is_equal_approx(r.neighbour_base(step), 1.0), "a diagonal foundation gets the same height %s" % step)
	T.ok(is_nan(r.neighbour_base(Vector2i(5, 5))), "far away the height is free")

	# Corners: half a cell, two edges, and the wall across.
	var c := Rules.new()
	T.ok(_put(c, "corner", o, 0, 0), "a corner stands on the ground")
	T.ok(not _put(c, "foundation", o), "and fills its cell")
	T.ok(_put(c, "wall", o, 0, 0) and _put(c, "wall", o, 0, 1), "walls fit on its two edges")
	T.ok(not _put(c, "wall", o, 0, 2), "but not where there is no ground")
	T.ok(not _put(c, "cupboard", o), "half a cell is too small for the cupboard")
	T.ok(not _put(c, "slant", o, 0, 1), "the slant has to lie like the corner")
	T.ok(_put(c, "slant", o, 0, 0), "then it closes the long side")
	T.ok(_put(c, "corner_floor", o, 1, 0), "a corner floor on top")
	T.ok(_put(c, "slant", o, 1, 0), "and the next slant")
	c.remove(Rules.key_of("corner", o, 0, 0))
	T.eq(c.collapse().size(), 5, "without the corner everything falls")

	var h := Rules.new()
	_put(h, "foundation", o)
	T.ok(_put(h, "half", o, 0, 0), "half a wall is a wall")
	T.ok(not _put(h, "floor", o, 1), "but carries nothing")
	_put(h, "wall", o, 0, 1)
	_put(h, "floor", o, 1)
	_put(h, "floor", Vector2i(-1, 0), 1)
	T.ok(h.stability("f/0/0") == 1.0 and h.stability("w/0/0/0/1") > 0.9, "low pieces stand firm")
	T.ok(h.stability("c/1/-1/0") < h.stability("c/1/0/0") * 0.6, "a floor that sticks out does not")

	# The builder only asks about the cells the player looks at.
	var town := Rules.new()
	for x in 6:
		for z in 6:
			_put(town, "foundation", Vector2i(x, z))
			_put(town, "wall", Vector2i(x, z))
	var asked := [0]
	var near := func(cell: Vector2i, _level: int, _base: float) -> bool:
		asked[0] += 1
		return cell == Vector2i(3, 3)
	var found := town.options("window", 0, near)
	var expected := town.options("window").filter(func(e: Dictionary) -> bool: return e["cell"] == Vector2i(3, 3))
	var keys := found.map(func(e: Dictionary) -> String: return e["key"])
	T.ok(not expected.is_empty() and expected.all(func(e: Dictionary) -> bool: return e["key"] in keys),
			"the near slots are all found")
	T.ok(found.size() < 10, "the far ones are left out (%d)" % found.size())
	T.ok(asked[0] <= 64 * 2, "every cell is asked about once (%d)" % asked[0])

	T.eq(Rules.next_tier("Twig"), "Wood", "twig becomes wood")
	T.eq(Rules.next_tier("Armored"), "", "armored is the end")
	T.eq(Rules.tier_cost("Wood"), {"wood": 200}, "wood costs 200")
	T.eq(Rules.tier_cost("Stone"), {"stone": 300}, "the stone price comes from the shared data")
	T.eq(Rules.repair_cost("Stone"), {"stone": 30}, "a repair costs a tenth")
	T.eq(Rules.repair_cost("Twig"), {}, "twig repairs are free")
	T.eq(Rules.upkeep(["Wood", "Wood", "Stone", "Twig"]), {"wood": 8, "stone": 6}, "the daily upkeep adds up")
