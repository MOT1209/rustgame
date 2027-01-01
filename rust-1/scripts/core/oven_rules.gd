class_name OvenRules
extends RefCounted
## Campfire, furnace and recycler: what goes in, what comes out, what it burns.
## Pure: works on a SlotInventory and a state { lit, fuel, work }.

const Crafting := preload("res://scripts/core/crafting.gd")

const KINDS := {
	"campfire": {"burn": 4.0, "time": 8.0, "batch": 1, "turns": {"raw_meat": "cooked_meat"}},
	"furnace": {"burn": 1.5, "time": 3.0, "batch": 5, "turns": {"iron": "frag"}},
	"recycler": {"burn": 0.0, "time": 2.0, "batch": 1, "turns": {}},
}
## Found things without a recipe.
const SCRAP := {
	"gear_comp": {"scrap": 8, "frag": 12}, "pipe": {"scrap": 5, "frag": 10}, "spring": {"scrap": 8, "hqm": 1},
	"sewing": {"scrap": 3, "cloth": 10},
}


static func start(fuel := 0.0) -> Dictionary:
	return {"lit": fuel > 0.0, "fuel": fuel, "work": 0.0}


## What the recycler makes of one piece: half of the recipe.
static func recycled(id: String) -> Dictionary:
	if SCRAP.has(id):
		return SCRAP[id]
	for recipe in Crafting.all_recipes().values():
		if recipe["result"]["itemId"] == id:
			var out := {}
			var ingredients := Crafting.ingredients_of(recipe)
			for item in ingredients:
				var half := int(ingredients[item] * 0.5 / int(recipe["result"].get("count", 1)))
				if half > 0:
					out[item] = half
			return out
	return {}


## The next thing to work on: { id, count, out: {item: count} }, or {}.
static func next(inv: SlotInventory, kind: String) -> Dictionary:
	var rule: Dictionary = KINDS[kind]
	for item in inv.items:
		var id: String = item["id"]
		if kind == "recycler":
			var out := recycled(id)
			if not out.is_empty():
				return {"id": id, "count": 1, "out": out}
		elif rule["turns"].has(id):
			var n := mini(rule["batch"], int(item["count"]))
			return {"id": id, "count": n, "out": {rule["turns"][id]: n}}
	return {}


static func can_light(inv: SlotInventory, state: Dictionary, kind: String) -> bool:
	if kind == "recycler":
		return not next(inv, kind).is_empty()
	return state["fuel"] > 0.0 or inv.has("wood")


## Lets time pass. Returns true when the contents changed.
static func advance(inv: SlotInventory, state: Dictionary, kind: String, delta: float) -> bool:
	var changed := false
	var rule: Dictionary = KINDS[kind]
	while state["lit"] and delta > 0.0:
		var step := minf(delta, 0.5)
		delta -= step
		if rule["burn"] > 0.0:
			state["fuel"] -= step
			if state["fuel"] <= 0.0:
				if inv.remove("wood", 1) == 1:
					state["fuel"] += rule["burn"]
					changed = true
				else:
					state["fuel"] = 0.0
					state["lit"] = false
					return true
		var job := next(inv, kind)
		if job.is_empty():
			state["work"] = 0.0
			if kind == "recycler":
				state["lit"] = false
				return true
			continue
		state["work"] += step
		if state["work"] >= rule["time"]:
			state["work"] = 0.0
			changed = _finish(inv, job) or changed
	return changed


static func _finish(inv: SlotInventory, job: Dictionary) -> bool:
	var before := inv.to_array()
	inv.remove(job["id"], job["count"])
	for item in job["out"]:
		if inv.add(item, job["out"][item]) < job["out"][item]:
			inv.load_array(before)  # no room: wait, lose nothing
			return false
	return true
