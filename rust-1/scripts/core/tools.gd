class_name ToolRules
extends RefCounted
## What tools do: how long they last, how much they gather, how hard they hit.

## Hits until it breaks. What is not listed never wears out.
const HITS := {
	"stone_hatchet": 150, "stone_pickaxe": 150, "metal_hatchet": 400, "metal_pickaxe": 400,
	"spear": 60, "bow": 120, "machete": 150, "pistol": 250,
}
## kind of node -> the tools for it and how many times the bare-hand amount they bring.
const GATHER := {
	"Axe": {"stone_hatchet": 2, "metal_hatchet": 3},
	"Pickaxe": {"stone_pickaxe": 2, "metal_pickaxe": 3},
}
## Hitting something alive: damage, how far it reaches, seconds between hits.
const FISTS := [5.0, 3.0, 0.45]
const MELEE := {
	"stone_hatchet": [20.0, 3.2, 0.5], "stone_pickaxe": [20.0, 3.2, 0.5], "hammer": [15.0, 3.0, 0.5],
	"metal_hatchet": [26.0, 3.2, 0.5], "metal_pickaxe": [26.0, 3.2, 0.5], "torch": [12.0, 3.0, 0.5],
	"spear": [30.0, 4.6, 0.75], "machete": [35.0, 3.4, 0.45],
}
const ARROW := 45.0
const BULLET := 40.0
const REPAIR_SHARE := 0.3


static func melee(id: String) -> Array:
	return MELEE.get(id, FISTS)


static func power(kind: String, tool: String) -> int:
	return GATHER.get(kind, {}).get(tool, 1)


## 1 = new, 0 = broken.
static func condition(item: Dictionary) -> float:
	var hits: int = HITS.get(item.get("id", ""), 0)
	return 1.0 if hits == 0 else clampf(1.0 - float(item.get("wear", 0)) / hits, 0.0, 1.0)


## What a repair costs: a share of the recipe, less for a tool that is nearly new.
static func repair_cost(item: Dictionary, ingredients: Dictionary) -> Dictionary:
	var out := {}
	var worn := 1.0 - condition(item)
	if worn > 0.0:
		for id in ingredients:
			out[id] = ceili(ingredients[id] * REPAIR_SHARE * worn)
	return out
