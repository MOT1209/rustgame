extends Node
## Global inventory — the player's bag.
##
## Backed by StorageInventory (the port of js/inventory/storage.js), so the
## stack limits and the known-item rules come from the SHARED seed data
## (res://data/seed/items.json) instead of a hand-written list.
##
## The capacity counts STACKS (slots), like the storage boxes do: 18 different
## items, 30 with a backpack. How much fits in one stack comes from the seed
## data. (It used to count single pieces — 60 — which made most of the shared
## recipes impossible: a stone hatchet alone needs 300.)

const Storage := preload("res://scripts/core/storage_inventory.gd")
const Crafting := preload("res://scripts/core/crafting.gd")
const Items := preload("res://scripts/core/items.gd")

signal changed

const BASE_CAPACITY := 18
const BACKPACK_CAPACITY := 30

## The prototype used its own item ids; the shared seed data (the same ids
## the JS game and the Unity port use) is the source of truth. These aliases
## keep the old ids working.
const ITEM_ALIASES := {
	"food": "canned_food",
	"medkit": "syringe",
}

var capacity := BASE_CAPACITY

var _inv: StorageInventory


func _ready() -> void:
	_inv = Storage.new([], Items.registry(), capacity)


## Maps a legacy id onto the shared one.
func resolve_id(item: String) -> String:
	return ITEM_ALIASES.get(item, item)


func add(item: String, amount: int = 1) -> bool:
	# The backpack is a capacity upgrade, not a stackable item.
	if item == "backpack":
		grant_backpack()
		return true
	var id := resolve_id(item)
	if not _inv.can_accept(id, amount):
		if _inv.count(id) > 0:
			GameEvents.show_message("لا تستطيع حمل المزيد من: %s" % Texts.item(id))
		else:
			GameEvents.show_message("الحقيبة ممتلئة!")
		return false
	var added := _inv.add(id, amount)
	if added <= 0:
		return false
	changed.emit()
	GameEvents.notify_inventory_changed()
	return true


## Adds what fits and returns how much that was. Shows no message.
func add_up_to(item: String, amount: int) -> int:
	return _moved(_inv.add(resolve_id(item), amount))


## How many more of this item fit.
func room_for(item: String) -> int:
	return _inv.room_for(resolve_id(item))


func has(item: String, amount: int = 1) -> bool:
	return _inv.has(resolve_id(item), amount)


func consume(item: String, amount: int = 1) -> bool:
	if not _inv.consume(resolve_id(item), amount):
		return false
	changed.emit()
	GameEvents.notify_inventory_changed()
	return true


func count(item: String) -> int:
	return _inv.count(resolve_id(item))


func total_count() -> int:
	return _inv.total()


## The number of different stacks in the bag (what the capacity limits).
func used_slots() -> int:
	return _inv.items.size()


## The bag's contents as [{ id, count }] — a copy, safe to iterate.
func list_items() -> Array:
	return _inv.to_array()


## Crafts a recipe from the shared recipe data. Returns the craft result
## dictionary (ok / crafted / granted / missing / error).
func craft(recipe_id: String, qty: int = 1) -> Dictionary:
	var recipe := Crafting.get_recipe(recipe_id)
	if recipe.is_empty():
		return {"ok": false, "crafted": 0, "granted": 0, "missing": {}, "error": "unknown recipe"}
	var result := Crafting.craft(recipe, _inv, qty)
	if result["ok"]:
		changed.emit()
		GameEvents.notify_inventory_changed()
	else:
		GameEvents.show_message("لا يمكن الصنع: المواد ناقصة أو الحقيبة ممتلئة")
	return result


func grant_backpack() -> void:
	capacity = BACKPACK_CAPACITY
	_inv.max_slots = capacity
	GameEvents.show_message("حقيبة ظهر! صار عندك %d خانة" % capacity)
	GameEvents.notify_inventory_changed()


## Moves as much of one stack as fits. Returns the amount moved.
func move_to(other: StorageInventory, item: String) -> int:
	return _moved(_inv.transfer_to(other, item, _inv.count(item)))


func move_from(other: StorageInventory, item: String) -> int:
	return _moved(other.transfer_to(_inv, item, other.count(item)))


func _moved(amount: int) -> int:
	if amount > 0:
		changed.emit()
		GameEvents.notify_inventory_changed()
	return amount


## Fills the bag from a saved game.
func restore(items: Array, slots: int) -> void:
	capacity = clampi(slots, BASE_CAPACITY, BACKPACK_CAPACITY)
	_inv = Storage.from_array(items, Items.registry(), capacity)
	changed.emit()
	GameEvents.notify_inventory_changed()


func reset() -> void:
	capacity = BASE_CAPACITY
	_inv = Storage.new([], Items.registry(), capacity)
	changed.emit()
	GameEvents.notify_inventory_changed()
