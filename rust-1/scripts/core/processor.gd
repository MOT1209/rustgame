class_name Processor
extends RefCounted
## Turns what lies in a storage into something else while time passes: meat on a
## fire, ore in a furnace, seeds in a farm. Pure: no Node, no scene.
##
## recipe: {in, out, time, batch: how many at once (1), most: stop at this many,
##          rain: how many times faster in the rain (1)}

var storage: SlotInventory
var recipes: Array
## What is being made now; {} = idle.
var current: Dictionary = {}
var elapsed := 0.0


func _init(store: SlotInventory, list: Array) -> void:
	storage = store
	recipes = list


func tick(delta: float, raining := false) -> void:
	if current.is_empty() or _times(current) == 0:
		current = _next()
		elapsed = 0.0
	if current.is_empty():
		return
	elapsed += delta * (float(current.get("rain", 1.0)) if raining else 1.0)
	if elapsed >= current["time"]:
		_finish()


## 0..1
func progress() -> float:
	return 0.0 if current.is_empty() else clampf(elapsed / current["time"], 0.0, 1.0)


func _next() -> Dictionary:
	for recipe in recipes:
		if _times(recipe) > 0:
			return recipe
	return {}


## How often the recipe can be made at once with what is there.
func _times(recipe: Dictionary) -> int:
	var times := int(recipe.get("batch", 1))
	for id in recipe["in"]:
		times = mini(times, storage.count(id) / int(recipe["in"][id]))
	for id in recipe["out"]:
		if recipe.has("most"):
			times = mini(times, int(recipe["most"]) - storage.count(id))
		# The last of an ingredient frees its slot for the result.
		if storage.room_for(id) <= 0 and not _frees_a_slot(recipe):
			times = 0
	return maxi(0, times)


func _frees_a_slot(recipe: Dictionary) -> bool:
	return recipe["in"].keys().any(func(id: String) -> bool: return storage.count(id) == int(recipe["in"][id]))


func _finish() -> void:
	var times := _times(current)
	for id in current["in"]:
		storage.remove(id, int(current["in"][id]) * times)
	for id in current["out"]:
		storage.add(id, int(current["out"][id]) * times)
	elapsed = 0.0
	current = _next()
