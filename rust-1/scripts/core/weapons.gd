class_name Weapons
extends RefCounted
## What every weapon and tool does. Pure data.

## wait: seconds until the next swing. reach: metres from the eyes.
const MELEE := {
	"": {"damage": 5.0, "reach": 2.8, "wait": 0.45},
	"torch": {"damage": 10.0, "reach": 2.8, "wait": 0.5},
	"hammer": {"damage": 15.0, "reach": 2.8, "wait": 0.5},
	"stone_hatchet": {"damage": 20.0, "reach": 2.9, "wait": 0.45},
	"stone_pickaxe": {"damage": 20.0, "reach": 2.9, "wait": 0.45},
	"iron_pickaxe": {"damage": 28.0, "reach": 2.9, "wait": 0.45},
	"iron_axe": {"damage": 34.0, "reach": 2.9, "wait": 0.45},
	"spear": {"damage": 30.0, "reach": 4.0, "wait": 0.7},
	"club": {"damage": 30.0, "reach": 2.9, "wait": 0.6},
	"machete": {"damage": 40.0, "reach": 3.0, "wait": 0.5},
	"sword": {"damage": 50.0, "reach": 3.2, "wait": 0.55},
}
## draw: seconds until the string is fully back; 0 = shoots at once.
const RANGED := {
	"bow": {"damage": 40.0, "speed": 36.0, "wait": 0.4, "draw": 0.6, "ammo": "arrow"},
	"crossbow": {"damage": 70.0, "speed": 52.0, "wait": 1.7, "draw": 0.0, "ammo": "bolt"},
}
## The tool group of a resource -> the tools that suit it, and how much more they give.
const TOOLS := {
	"Axe": {"stone_hatchet": 2, "iron_axe": 3},
	"Pickaxe": {"stone_pickaxe": 2, "iron_pickaxe": 3},
}


static func melee(id: String) -> Dictionary:
	return MELEE.get(id, MELEE[""])


static func gather_power(group: String, tool: String) -> int:
	return TOOLS.get(group, {}).get(tool, 1)


## A bow that is only half drawn shoots weakly (0..1 -> damage and speed).
static func draw_strength(held: float, full: float) -> float:
	return 1.0 if full <= 0.0 else clampf(held / full, 0.25, 1.0)
