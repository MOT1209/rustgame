class_name LootTables
extends RefCounted
## What lies in the crates of the outposts. `always` is certain, `rolls` picks
## that many from `maybe`. Entry: [item, least, most].

const TABLES := {
	# The chain: station -> green card -> depot -> blue card and suit -> laboratory.
	"station": {"always": [["green_card", 1, 1], ["fuse", 1, 1], ["scrap", 5, 10]], "rolls": 2,
			"maybe": [["canned_food", 1, 2], ["water", 1, 2], ["cloth", 10, 20], ["lgf", 3, 6]]},
	"depot": {"always": [["blue_card", 1, 1], ["fuse", 1, 1], ["hazmat_suit", 1, 1]], "rolls": 2,
			"maybe": [["scrap", 20, 35], ["syringe", 1, 1], ["frag", 40, 80], ["bolt", 5, 10]]},
	"basic": {"always": [["scrap", 6, 12]], "rolls": 2,
			"maybe": [["pipe", 1, 1], ["spring", 1, 1], ["cloth", 10, 25], ["bandage", 1, 2], ["arrow", 5, 10], ["lgf", 4, 8]]},
	"armory": {"always": [["pistol", 1, 1], ["ammo", 20, 30]], "rolls": 2,
			"maybe": [["ammo", 10, 20], ["pipe", 1, 2], ["spring", 1, 2], ["crossbow", 1, 1]]},
	"store": {"always": [["hqm", 15, 30], ["scrap", 30, 50]], "rolls": 2,
			"maybe": [["syringe", 1, 3], ["frag", 80, 150], ["metal_armor", 1, 1], ["ammo", 10, 20]]},
}


static func roll(table: String, rng: RandomNumberGenerator) -> Array:
	var picks: Array = TABLES[table]["always"].duplicate()
	var maybe: Array = TABLES[table]["maybe"].duplicate()
	for i in TABLES[table]["rolls"]:
		picks.append(maybe.pop_at(rng.randi_range(0, maybe.size() - 1)))
	var out := []
	for pick in picks:
		out.append({"id": pick[0], "count": rng.randi_range(pick[1], pick[2])})
	return out
