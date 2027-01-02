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
signal worn_changed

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

## What the player wears: one suit and a shield ("" = nothing).
var worn := {"body": "", "shield": ""}
## When each food began to rot, in ms of play time (see SpoilageSystem).
var spoiled_at: Dictionary = {}

var _inv: SlotInventory
var _play_ms := 0.0


func _ready() -> void:
	_inv = SlotInventory.new(capacity, Items.registry(), BELT)
	changed.connect(_watch_food)


# --- clothes ---

## Puts on what lies in a slot. What was worn goes back into that slot.
func wear(slot: int) -> void:
	var id: String = _inv.at(slot).get("id", "")
	var part := Clothing.part_of(id)
	if part.is_empty():
		return
	var before: String = worn[part]
	_inv.take(slot, 1)
	worn[part] = id
	if not before.is_empty():
		_inv.add(before, 1)
	worn_changed.emit()
	_moved(1)


func take_off(part: String) -> void:
	if worn[part].is_empty() or not add(worn[part]):
		return
	worn[part] = ""
	worn_changed.emit()


# --- tools wear out ---

## One hit or shot with the tool in this slot.
func use_up(slot: int) -> void:
	var item := _inv.at(slot)
	if not Weapons.LASTS.has(item.get("id", "")):
		return
	item["wear"] = int(item.get("wear", 0)) + 1
	if Weapons.condition(item) <= 0.0:
		_inv.take(slot, 1)
		Sound.play("break")
		GameEvents.show_message(tr("انكسر: %s") % Texts.item(item["id"]))
	_moved(1)


## What repairing the thing in this slot takes. {} = it needs nothing.
func repair_cost(slot: int) -> Dictionary:
	var item := _inv.at(slot)
	for recipe in Crafting.all_recipes().values():
		if recipe["result"]["itemId"] == item.get("id", ""):
			return Weapons.repair_cost(item, Crafting.ingredients_of(recipe))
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


# --- food rots ---

## Play time goes on; a closed game does not let the food rot.
func age(seconds: float) -> void:
	_play_ms += seconds * 1000.0


func _watch_food() -> void:
	var owned := _inv.items.map(func(item: Dictionary) -> String: return item["id"])
	for id in owned:
		SpoilageSystem.start_spoiling(id, spoiled_at, int(_play_ms))
	SpoilageSystem.prune(spoiled_at, owned)


func is_spoiled(id: String) -> bool:
	return SpoilageSystem.is_spoiled(id, spoiled_at, int(_play_ms))


## How much health eating this costs right now.
func spoiled_harm(id: String) -> float:
	return SpoilageSystem.penalty(id, spoiled_at, int(_play_ms))


## {id: seconds since it began to rot}, for the save.
func food_ages() -> Dictionary:
	var out := {}
	for id in spoiled_at:
		out[id] = SpoilageSystem.age_seconds(id, spoiled_at, int(_play_ms))
	return out


# --- the slots ---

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
	if _is_story_item(item):
		GameEvents.notify_deed("part:" + item)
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
	if _is_story_item(item):
		GameEvents.notify_deed("part:" + item)
		return amount
	return _moved(_inv.add(resolve_id(item), amount))


## Parts of the radio go into the journal, so they can never be lost.
static func _is_story_item(id: String) -> bool:
	return Items.get_item(id).get("category", "") == "Quest"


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
		GameEvents.notify_deed("make:" + recipe["result"]["itemId"])
		changed.emit()
		GameEvents.notify_inventory_changed()
	else:
		GameEvents.show_message("لا يمكن الصنع: المواد ناقصة أو الحقيبة ممتلئة")
	return result


func grant_backpack() -> void:
	capacity = BACKPACK_CAPACITY
	_inv.max_slots = capacity
	GameEvents.show_message(tr("حقيبة ظهر! زادت حقيبتك %d خانات") % (BACKPACK_CAPACITY - BASE_CAPACITY))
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


func sort_bag() -> void:
	_inv.sort()
	_moved(1)


func _moved(amount: int) -> int:
	if amount > 0:
		changed.emit()
		GameEvents.notify_inventory_changed()
	return amount


## Empties everything behind the belt and returns it as [{id, count, wear}].
func take_all_behind_belt() -> Array:
	var out := []
	for item in _inv.to_array():
		if item["slot"] >= BELT:
			_inv.take(item["slot"], item["count"])
			item.erase("slot")
			out.append(item)
	_moved(out.size())
	return out


## Fills the bag from a saved game.
func restore(items: Array, backpack: bool, saved_worn = {}, ages = {}) -> void:
	capacity = BACKPACK_CAPACITY if backpack else BASE_CAPACITY
	_inv = SlotInventory.new(capacity, Items.registry(), BELT)
	_inv.load_array(items)
	worn = {"body": "", "shield": ""}
	if saved_worn is Dictionary:
		for part in worn:
			if Clothing.part_of(str(saved_worn.get(part, ""))) == part:
				worn[part] = saved_worn[part]
	spoiled_at = {}
	if ages is Dictionary:
		for id in ages:
			spoiled_at[id] = int(_play_ms - float(ages[id]) * 1000.0)
	worn_changed.emit()
	changed.emit()
	GameEvents.notify_inventory_changed()


func reset() -> void:
	capacity = BASE_CAPACITY
	_inv = SlotInventory.new(capacity, Items.registry(), BELT)
	worn = {"body": "", "shield": ""}
	spoiled_at = {}
	worn_changed.emit()
	changed.emit()
	GameEvents.notify_inventory_changed()
