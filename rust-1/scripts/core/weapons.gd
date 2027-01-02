class_name Weapons
extends RefCounted
## What every weapon and tool does. Pure data.

## wait: seconds until the next swing. reach: metres from the eyes.
const MELEE := {
	"": {"damage": 5.0, "reach": 2.8, "wait": 0.45},
	"rock": {"damage": 10.0, "reach": 2.8, "wait": 0.45},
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
## instant: a bullet, which hits without flying.
const RANGED := {
	"bow": {"damage": 40.0, "speed": 36.0, "wait": 0.4, "draw": 0.6, "ammo": "arrow"},
	"crossbow": {"damage": 70.0, "speed": 52.0, "wait": 1.7, "draw": 0.0, "ammo": "bolt"},
	"pistol": {"damage": 45.0, "reach": 70.0, "wait": 0.35, "draw": 0.0, "ammo": "ammo", "instant": true},
}
## The tool group of a resource -> the tools that suit it, and how much more they give.
const TOOLS := {
	"Axe": {"stone_hatchet": 2, "iron_axe": 3},
	"Pickaxe": {"stone_pickaxe": 2, "iron_pickaxe": 3},
}

## Hits or shots until it breaks. What is not listed never wears out.
const LASTS := {
	"stone_hatchet": 150, "stone_pickaxe": 150, "iron_axe": 400, "iron_pickaxe": 400,
	"spear": 80, "club": 120, "machete": 150, "sword": 250, "bow": 120, "crossbow": 150, "pistol": 250,
}
const REPAIR_SHARE := 0.3


## 1 = new, 0 = broken. item: a stack of a SlotInventory.
static func condition(item: Dictionary) -> float:
	var hits: int = LASTS.get(item.get("id", ""), 0)
	return 1.0 if hits == 0 else clampf(1.0 - float(item.get("wear", 0)) / hits, 0.0, 1.0)


## A share of what the thing is made of, less when it is nearly new.
static func repair_cost(item: Dictionary, ingredients: Dictionary) -> Dictionary:
	var out := {}
	var worn := 1.0 - condition(item)
	if worn > 0.0:
		for id in ingredients:
			out[id] = ceili(ingredients[id] * REPAIR_SHARE * worn)
	return out


static func melee(id: String) -> Dictionary:
	return MELEE.get(id, MELEE[""])


static func gather_power(group: String, tool: String) -> int:
	return TOOLS.get(group, {}).get(tool, 1)


## A bow that is only half drawn shoots weakly (0..1 -> damage and speed).
static func draw_strength(held: float, full: float) -> float:
	return 1.0 if full <= 0.0 else clampf(held / full, 0.25, 1.0)
