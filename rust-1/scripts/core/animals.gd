class_name AnimalState
extends RefCounted
## Animal combat + corpse looting — a port of js/world/animals.ts.
##
## The numbers decide whether a wolf fight is winnable, so they live here (and
## are unit-tested) instead of inside a scene script.
##
## Pure: no Node, no scene.

enum Type { WOLF, BEAR, SCIENTIST }

const FIST_DAMAGE := 5.0
const STONE_TOOL_DAMAGE := 20.0
const WEAPON_DAMAGE := 30.0

## health, damage, attack cooldown, agro range, attack range, loot.
const TYPES := {
	Type.WOLF: {
		"id": "wolf", "name": "Wolf",
		"health": 50.0, "damage": 12.0, "attack_cooldown": 1.2,
		"agro_range": 18.0, "attack_range": 2.5,
		"loot": {"raw_meat": 2, "cloth": 3, "bandage": 1},
	},
	Type.BEAR: {
		"id": "bear", "name": "Bear",
		"health": 120.0, "damage": 20.0, "attack_cooldown": 1.5,
		"agro_range": 16.0, "attack_range": 2.8,
		"loot": {"raw_meat": 4, "cloth": 5, "leather": 3, "bandage": 1},
	},
	Type.SCIENTIST: {
		"id": "scientist", "name": "Scientist",
		"health": 80.0, "damage": 8.0, "attack_cooldown": 0.8,
		"agro_range": 30.0, "attack_range": 12.0,
		"loot": {"scrap": 15, "frag": 10},
	},
}


## The damage a hit with the equipped tool deals.
## Stone tools kill a wolf in 3 hits, bare hands need 10 — and the wolf hits
## back for 12, so the fight stays a real risk.
static func tool_damage(tool_id: String) -> float:
	if tool_id.is_empty():
		return FIST_DAMAGE
	var t := tool_id.to_lower()
	if t.contains("hatchet") or t.contains("pickaxe") or t.contains("axe") or t.contains("pick"):
		return STONE_TOOL_DAMAGE
	if (t.contains("ak47") or t.contains("pistol") or t.contains("bow") or t.contains("spear")
			or t.contains("machete") or t.contains("knife") or t.contains("sword") or t.contains("hammer")):
		return WEAPON_DAMAGE
	return FIST_DAMAGE


class Animal:
	var type: int
	var health: float
	var max_health: float
	var looted := false

	func _init(animal_type: int = Type.WOLF) -> void:
		type = animal_type
		var def: Dictionary = TYPES.get(animal_type, TYPES[Type.WOLF])
		max_health = float(def["health"])
		health = max_health

	func get_def() -> Dictionary:
		return TYPES.get(type, TYPES[Type.WOLF])

	func get_name() -> String:
		return String(get_def()["name"])

	func is_dead() -> bool:
		return health <= 0.0

	## Applies damage and returns the amount actually dealt (0 when dead).
	func take_damage(amount: float) -> float:
		if is_dead():
			return 0.0
		if not is_finite(amount) or amount <= 0.0:
			return 0.0
		var before := health
		health = maxf(0.0, before - amount)
		return before - health

	## Takes the loot off the corpse. The FIRST call returns the items, the
	## second returns an empty dictionary — a corpse can only be looted once.
	func loot_once() -> Dictionary:
		if looted:
			return {}
		looted = true
		return (get_def()["loot"] as Dictionary).duplicate(true)
