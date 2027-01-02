class_name GameItems
extends RefCounted
## The item registry — loaded from the SHARED seed data, so the JS game,
## the Unity port and this Godot port can never drift apart.
##
## Source: res://data/seed/items.json + consumables.json
## (copies of unity/RustgameUnity/Assets/_Project/Data/Seed/*.json — a CI
## check keeps the copies byte-identical).
## data/island/ adds what only this game has (beds, swords, clothes, ...).

const ITEMS_PATHS := ["res://data/seed/items.json", "res://data/island/items.json"]
const CONSUMABLES_PATHS := ["res://data/seed/consumables.json", "res://data/island/consumables.json"]

static var _items: Dictionary = {}
static var _consumables: Dictionary = {}
static var _loaded := false


## The rows of one list in several JSON files, joined.
static func read_rows(paths: Array, key: String) -> Array:
	var rows := []
	for path: String in paths:
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary and data.get(key) is Array:
			rows.append_array(data[key])
	return rows


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	for entry in read_rows(ITEMS_PATHS, "items"):
		_items[entry["id"]] = entry
	for entry in read_rows(CONSUMABLES_PATHS, "consumables"):
		_consumables[entry["itemId"]] = entry


## The known item ids (a Dictionary keyed by id) — pass it to StorageInventory
## so unknown items are rejected.
static func registry() -> Dictionary:
	_ensure_loaded()
	return _items


static func get_item(id: String) -> Dictionary:
	_ensure_loaded()
	return _items.get(id, {})


static func is_known_item(id: String) -> bool:
	_ensure_loaded()
	return _items.has(id)


## The stack limit for an item (999 when unknown).
static func get_stack_limit(id: String) -> int:
	_ensure_loaded()
	var item: Dictionary = _items.get(id, {})
	if item.has("stackLimit"):
		return int(item["stackLimit"])
	return 999


## The food/medical definition for an item (empty when it is not consumable).
static func get_food_def(id: String) -> Dictionary:
	_ensure_loaded()
	return _consumables.get(id, {})


## Seconds before the item rots. 0 = never spoils.
static func get_spoil_seconds(id: String) -> float:
	var def := get_food_def(id)
	if def.has("spoilTimeSeconds"):
		return float(def["spoilTimeSeconds"])
	return 0.0


static func display_name(id: String) -> String:
	var item := get_item(id)
	if item.has("displayName"):
		return item["displayName"]
	return id
