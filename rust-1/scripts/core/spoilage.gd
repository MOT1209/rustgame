class_name SpoilageSystem
extends RefCounted
## Food that rots. How old a stack is stands in the stack itself
## (see SlotInventory), so it also rots in a box. Pure.

const Items := preload("res://scripts/core/items.gd")

## Health penalty when eating a spoiled item.
const PENALTY := {
	"berry": 8,
	"raw_meat": 15,
	"cooked_meat": 25,
	"fried_egg": 10, "carrot": 5, "stew": 20,
}


## Seconds an item stays fresh. 0 = never spoils.
static func spoil_seconds_for(id: String) -> float:
	return Items.get_spoil_seconds(id)


static func can_spoil(id: String) -> bool:
	return spoil_seconds_for(id) > 0.0


static func is_spoiled(id: String, age: float) -> bool:
	return can_spoil(id) and age >= spoil_seconds_for(id)


## The health penalty for eating it at this age (0 when it is still fresh).
static func penalty(id: String, age: float) -> float:
	return float(PENALTY.get(id, 0)) if is_spoiled(id, age) else 0.0
