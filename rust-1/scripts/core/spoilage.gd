class_name SpoilageSystem
extends RefCounted
## Food spoilage — a port of js/inventory/spoilage.js.
## The rot clock is per item id, starts when the player first picks the item
## up, and is persisted with the save (so reloading cannot reset it).
##
## Pure: the clock is a plain Dictionary (item id → epoch ms).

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


## Starts the rot clock. It is never reset by picking up more of the same
## item — the oldest portion is the one that rots.
static func start_spoiling(id: String, spoiled_at: Dictionary, now_ms: int) -> Dictionary:
	if spoiled_at == null:
		return spoiled_at
	if not can_spoil(id):
		return spoiled_at
	if not spoiled_at.has(id):
		spoiled_at[id] = now_ms
	return spoiled_at


## Seconds since the item started rotting (0 when it never rots).
static func age_seconds(id: String, spoiled_at: Dictionary, now_ms: int) -> float:
	if not can_spoil(id) or spoiled_at == null or not spoiled_at.has(id):
		return 0.0
	return maxf(0.0, float(now_ms - int(spoiled_at[id])) / 1000.0)


static func is_spoiled(id: String, spoiled_at: Dictionary, now_ms: int) -> bool:
	var seconds := spoil_seconds_for(id)
	if seconds <= 0.0:
		return false
	return age_seconds(id, spoiled_at, now_ms) >= seconds


## The ids that are spoiled right now.
static func spoiled_ids(spoiled_at: Dictionary, now_ms: int) -> Array:
	var out: Array = []
	if spoiled_at == null:
		return out
	for id in spoiled_at:
		if is_spoiled(String(id), spoiled_at, now_ms):
			out.append(id)
	return out


## The health penalty for eating a spoiled item (0 when it is still fresh).
static func penalty(id: String, spoiled_at: Dictionary, now_ms: int) -> float:
	if not is_spoiled(id, spoiled_at, now_ms):
		return 0.0
	return float(PENALTY.get(id, 0))


## Drops the clocks of items the player no longer has.
static func prune(spoiled_at: Dictionary, owned_ids: Array) -> Dictionary:
	if spoiled_at == null:
		return spoiled_at
	for id in spoiled_at.keys():
		if not owned_ids.has(id):
			spoiled_at.erase(id)
	return spoiled_at
