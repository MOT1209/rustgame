extends RefCounted
## Tests for the random islands of new games: whatever the seed, the places of
## the story stand on dry, level ground and every region is there.

const T := preload("res://tests/test_framework.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const START := Vector2(-3, 108)
const WRECK := Vector2(-12, 117)


static func run_all() -> void:
	T.suite("islands")
	var old := Terrain.new()
	old._choose(Terrain.FIRST_SEED)
	T.eq(old.snow_center, Terrain.REGIONS[0], "the island of older saves is as it was")
	var orders := {}
	for i in 12:
		var land := Terrain.new()
		var s := Terrain.random_seed([START, WRECK])
		land._choose(s)
		orders[land.snow_center] = true
		T.ok(land._shape(START.x, START.y) > 1.3, "island %d has a beach at the start" % s)
		for at: Vector2 in Terrain.CLEARINGS:
			T.ok(absf(land._shape(at.x, at.y) - Terrain.ROAD_HEIGHT) < 0.01, "island %d is level at %s" % [s, at])
		var seen := {}
		for x in range(-110, 111, 10):
			for z in range(-110, 111, 10):
				if land._shape(x, z) > 0.3:
					seen[land.biome_at(x, z)] = seen.get(land.biome_at(x, z), 0) + 1
		T.ok(["snow", "swamp", "dry", "grass"].all(func(b: String) -> bool: return seen.get(b, 0) >= 6), "island %d has every region %s" % [s, seen])
		land.free()
	T.ok(orders.size() > 1, "the mountains are not always in the same place")
	old.free()
