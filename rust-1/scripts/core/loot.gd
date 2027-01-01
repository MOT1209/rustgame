class_name LootTables
extends RefCounted
## What lies in the crates. `always` is certain, `rolls` picks from `maybe`.
## Entry: [item, least, most].

const TABLES := {
	# The petrol station starts the chain: its box always holds card and fuse.
	"station": {"always": [["green_card", 1, 1], ["fuse", 1, 1], ["scrap", 5, 10]], "rolls": 2,
			"maybe": [["canned_food", 1, 2], ["water", 1, 2], ["cloth", 10, 20], ["lgf", 3, 6]]},
	"basic": {"always": [["scrap", 6, 12]], "rolls": 2,
			"maybe": [["pipe", 1, 1], ["gear_comp", 1, 1], ["cloth", 10, 25], ["bandage", 1, 2], ["arrow", 5, 10], ["sewing", 1, 1], ["lgf", 4, 8]]},
	"relay": {"always": [["blue_card", 1, 1], ["fuse", 1, 1], ["scrap", 25, 40]], "rolls": 3,
			"maybe": [["pipe", 1, 2], ["gear_comp", 1, 3], ["spring", 1, 1], ["syringe", 1, 1], ["ammo", 10, 20], ["frag", 60, 120], ["sewing", 1, 2]]},
	"good": {"always": [["scrap", 20, 35], ["frag", 40, 90]], "rolls": 3,
			"maybe": [["pipe", 1, 2], ["gear_comp", 1, 3], ["syringe", 1, 1], ["sewing", 1, 2], ["ammo", 8, 16], ["hide_vest", 1, 1], ["metal_hatchet", 1, 1]]},
	"best": {"always": [["hqm", 15, 30], ["scrap", 30, 50]], "rolls": 3,
			"maybe": [["pistol", 1, 1], ["ammo", 20, 40], ["syringe", 1, 2], ["hazmat", 1, 1], ["metal_plate", 1, 1], ["metal_mask", 1, 1], ["gear_comp", 2, 4], ["spring", 1, 2]]},
}


static func roll(table: String, rng: RandomNumberGenerator) -> Array:
	var out := []
	var t: Dictionary = TABLES[table]
	var picks: Array = t["always"].duplicate()
	var maybe: Array = t["maybe"].duplicate()
	for i in mini(t["rolls"], maybe.size()):
		picks.append(maybe.pop_at(rng.randi_range(0, maybe.size() - 1)))
	for p in picks:
		out.append({"id": p[0], "count": rng.randi_range(p[1], p[2])})
	return out
