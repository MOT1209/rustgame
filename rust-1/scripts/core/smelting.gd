class_name SmeltSystem
extends RefCounted
## Smelting — a port of js/world/smelting.js.
## A smelt runs at a furnace: you feed it ore and fuel, wait, and collect the
## result. The caller owns the clock, so the session stays deterministic.
##
## Pure: no Node, no scene.

const RECIPES := {
	"iron": {
		"id": "iron", "input": "iron", "output": "frag", "count": 1,
		"fuel": "wood", "fuel_count": 2, "time_sec": 8.0, "label": "Smelt iron",
	},
	"sulfur": {
		"id": "sulfur", "input": "sulfur", "output": "sulfur", "count": 1,
		"fuel": "wood", "fuel_count": 3, "time_sec": 12.0, "label": "Roast sulfur",
	},
}


static func get_recipe(recipe_id: String) -> Dictionary:
	return RECIPES.get(recipe_id, {})


## Can the recipe start right now? `count_of` returns how many of an item the
## player carries.
static func can_smelt(recipe_id: String, count_of: Callable) -> bool:
	var recipe := get_recipe(recipe_id)
	if recipe.is_empty():
		return false
	if int(count_of.call(String(recipe["input"]))) < 1:
		return false
	return int(count_of.call(String(recipe["fuel"]))) >= int(recipe["fuel_count"])


class Session:
	var recipe: Dictionary
	var started_at_ms: int
	var collected := false

	func _init(recipe_id: String, started_at: int) -> void:
		recipe = SmeltSystem.get_recipe(recipe_id)
		started_at_ms = started_at

	func is_valid() -> bool:
		return not recipe.is_empty()

	func duration_ms() -> float:
		return float(recipe.get("time_sec", 0.0)) * 1000.0

	func elapsed_ms(now_ms: int) -> float:
		if not is_valid():
			return 0.0
		return maxf(0.0, float(now_ms - started_at_ms))

	## 0 → 1, clamped.
	func progress01(now_ms: int) -> float:
		if not is_valid() or duration_ms() <= 0.0:
			return 1.0
		return minf(1.0, elapsed_ms(now_ms) / duration_ms())

	func is_done(now_ms: int) -> bool:
		if not is_valid():
			return false
		return elapsed_ms(now_ms) >= duration_ms()

	func percent(now_ms: int) -> int:
		return int(round(progress01(now_ms) * 100.0))

	## Takes the result out of the furnace — the first time it is done, and
	## never again.
	func collect(now_ms: int) -> Dictionary:
		if not is_valid() or collected or not is_done(now_ms):
			return {}
		collected = true
		return {"output": recipe["output"], "count": int(recipe["count"])}
