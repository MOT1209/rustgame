extends Node
## Global inventory — the player's bag.
##
## Backed by StorageInventory (the port of js/inventory/storage.js), so the
## stack limits and the known-item rules come from the SHARED seed data
## (res://data/seed/items.json) instead of a hand-written list.
##
## The capacity counts SLOTS: the 6 of the belt and 24 behind it, 30 with a
## backpack. How much fits in one stack comes from the seed data.

const Crafting := preload("res://scripts/core/crafting.gd")
const Items := preload("res://scripts/core/items.gd")

signal changed

const BELT := 6
const BASE_CAPACITY := 30
const BACKPACK_CAPACITY := 36

## The prototype used its own item ids; the shared seed data (the same ids
## the JS game and the Unity port use) is the source of truth. These aliases
## keep the old ids working.
const ITEM_ALIASES := {
	"food": "canned_food",
	"medkit": "syringe",
}

var capacity := BASE_CAPACITY
## Recipes learned at the research table: id -> true.
var learned: Dictionary = {}

## What the player wears.
var wear := ClothingRules.Wear.new()

var _inv: SlotInventory


func _ready() -> void:
	_inv = SlotInventory.new(capacity, Items.registry(), BELT)


## The slots themselves. Change them only through this script.
func bag() -> SlotInventory:
	return _inv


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


## The number of stacks in the bag (what the capacity limits).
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
	GameEvents.show_message("حقيبة ظهر! زادت حقيبتك %d خانات" % (BACKPACK_CAPACITY - BASE_CAPACITY))
	_moved(1)


## Drags a stack (or `amount` of it) from one slot onto another.
func move_slot(from_inv: SlotInventory, from: int, to_inv: SlotInventory, to: int, amount := 0) -> int:
	return _moved(from_inv.move(from, to_inv, to, amount))


## Sends a stack to the other side, or between the belt and the bag.
func send_slot(from_inv: SlotInventory, from: int, to_inv: SlotInventory) -> int:
	if from_inv != to_inv:
		return _moved(from_inv.send(from, to_inv))
	return _moved(_inv.send(from, _inv, BELT, capacity) if from < BELT else _inv.send(from, _inv, 0, BELT))


func split_slot(from: int) -> int:
	return _moved(_inv.split(from))


## One hit with the tool in this slot. True when it just broke.
func wear_out(slot: int) -> bool:
	var item := _inv.at(slot)
	if item.is_empty() or not ToolRules.HITS.has(item["id"]):
		return false
	item["wear"] = int(item.get("wear", 0)) + 1
	var broken := ToolRules.condition(item) <= 0.0
	if broken:
		_inv.take(slot, 1)
		Sfx.play("break")
		GameEvents.show_message("انكسر: %s" % Texts.item(item["id"]))
	_moved(1)
	return broken


func repair_cost(slot: int) -> Dictionary:
	var item := _inv.at(slot)
	for recipe in Crafting.all_recipes().values():
		if recipe["result"]["itemId"] == item.get("id", ""):
			return ToolRules.repair_cost(item, Crafting.ingredients_of(recipe))
	return {}


func repair(slot: int) -> bool:
	var cost := repair_cost(slot)
	for id in cost:
		if not has(id, cost[id]):
			return false
	for id in cost:
		_inv.consume(id, cost[id])
	_inv.at(slot).erase("wear")
	_moved(1)
	return true


func knows(recipe: String) -> bool:
	return Crafting.learn_cost(recipe) == 0 or learned.has(recipe)


func learn(recipe: String) -> bool:
	if knows(recipe) or not _inv.consume("scrap", Crafting.learn_cost(recipe)):
		return false
	learned[recipe] = true
	_moved(1)
	return true


## Puts one thing back as it was (a thrown spear keeps its wear).
func add_worn(id: String, wear: int) -> bool:
	if not add(id, 1):
		return false
	if wear > 0:
		for item in _inv._stacks(id):
			if item.get("wear", 0) == 0:
				item["wear"] = wear
				break
	return true


## Everything the player carries, for the sack. The bag is empty afterwards.
func take_all() -> Array:
	var all := _inv.to_array()
	for item in wear.to_array():
		all.append({"id": item["id"], "count": 1})
	_inv.items.clear()
	wear.items.clear()
	_moved(1)
	return all


## Puts on a garment from the bag; what was worn there comes back.
func put_on(slot: int) -> bool:
	var to := ClothingRules.slot_of(_inv.at(slot).get("id", ""))
	return to >= 0 and move_slot(_inv, slot, wear, to) > 0


func protection() -> Dictionary:
	return ClothingRules.protection(wear.ids())


func sort_bag() -> void:
	_inv.sort()
	_moved(1)


func _moved(amount: int) -> int:
	if amount > 0:
		changed.emit()
		GameEvents.notify_inventory_changed()
	return amount


## Fills the bag from a saved game.
func restore(items: Array, backpack: bool, worn := []) -> void:
	wear = ClothingRules.Wear.new()
	wear.load_array(worn)
	capacity = BACKPACK_CAPACITY if backpack else BASE_CAPACITY
	_inv = SlotInventory.new(capacity, Items.registry(), BELT)
	_inv.load_array(items)
	changed.emit()
	GameEvents.notify_inventory_changed()


func reset() -> void:
	learned = {}
	wear = ClothingRules.Wear.new()
	capacity = BASE_CAPACITY
	_inv = SlotInventory.new(capacity, Items.registry(), BELT)
	changed.emit()
	GameEvents.notify_inventory_changed()
