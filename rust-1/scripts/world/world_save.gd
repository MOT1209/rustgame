class_name WorldSave
extends RefCounted
## Turns the running world into a save dictionary and back. The files, slots
## and migration live in scripts/core/save_system.gd.
##
## Trees, stones and loot are not stored one by one: the world seed puts them
## in the same places every time, so only what is GONE is saved.

const Config := preload("res://scripts/core/config.gd")

## Raise this when world.gd places things differently: the saved node numbers
## would then mean other nodes. Everything else in the save stays valid.
const LAYOUT := 3

const STATS := ["health", "hunger", "thirst", "stamina", "temperature", "radiation", "bleeding"]


static func capture(world: Node) -> Dictionary:
	var player: Node3D = world.player
	var data := SaveSystem.blank()
	var stats := {}
	for key in STATS:
		stats[key] = player.get(key)
	data["player"] = {
		"position": _to_dict(player.global_position),
		"rotation": {"y": player.rotation.y},
		"stats": stats, "belt": [], "dead": false,
	}
	data["inventory"] = Inventory.list_items()
	data["time"] = world._time_of_day * Config.DAY_LENGTH
	data["world"]["day"] = world.day
	data["world"]["respawns"] = _pairs(world.regrowing)
	for node: Node3D in world.structures():
		var item := {
			"type": node.get_meta("structure"),
			"position": _to_dict(node.position),
			"rotation": node.rotation.y,
		}
		if node.has_method("save_data"):
			item.merge(node.save_data())
		data["buildings"]["structures"].append(item)
	data["godot"] = {
		"seed": world.world_seed,
		"layout": LAYOUT,
		"backpack": Inventory.capacity > Inventory.BASE_CAPACITY,
		"belt": player.belt_slot,
		"loot": _pairs(world.loot_waiting),
		"difficulty": world.difficulty,
		"weather": {"state": world.weather.state, "left": world.weather.left},
		"journal": world.story.journal.save_data(),
		"look": world.look,
		"crates": world.outposts.values().map(func(place: Outpost) -> Dictionary: return place.save_data()),
		"worn": Inventory.worn.duplicate(),
		"played": SlotInventory.clock,
		"night": world.wildlife.save_night(),
		"spawn": _to_dict(player._spawn_pos),
		"dropped": _dropped(world),
	}
	return data


## What lies on the ground, and the arrows that are still in the air.
static func _dropped(world: Node) -> Array:
	var out := []
	for thing: Node3D in world.get_tree().get_nodes_in_group("dropped"):
		if thing.is_queued_for_deletion():
			continue
		var entry := {"id": thing.item_id, "count": thing.amount, "position": _to_dict(thing.position)}
		if thing.wear > 0:
			entry["wear"] = thing.wear
		if thing.born >= 0.0:
			entry["born"] = thing.born
		out.append(entry)
	for arrow: Node3D in world.get_tree().get_nodes_in_group("flying"):
		var at := arrow.position
		at.y = maxf(world.terrain.height_at(at.x, at.z), 0.0)
		out.append({"id": arrow.ammo, "count": 1, "position": _to_dict(at)})
	return out


## The part that must be known BEFORE the world is filled.
static func prepare(world: Node, data: Dictionary) -> void:
	var extra: Dictionary = data["godot"]
	world.world_seed = int(extra.get("seed", world.world_seed))
	world.day = int(data["world"]["day"])
	world.look = Looks.read(extra.get("look"))
	SlotInventory.clock = float(extra.get("played", 0.0))
	world.difficulty = str(extra.get("difficulty", "normal"))
	world._time_of_day = fposmod(float(data["time"]) / Config.DAY_LENGTH, 1.0)
	if int(extra.get("layout", 0)) == LAYOUT:
		world.regrowing = _from_pairs(data["world"]["respawns"])
		world.loot_waiting = _from_pairs(extra.get("loot", []))


## The rest, once the world stands.
static func restore(world: Node, data: Dictionary) -> void:
	var extra: Dictionary = data["godot"]
	# Before the belt, a save held the number of slots: 30 was the backpack.
	Inventory.restore(data["inventory"], extra.get("backpack", int(extra.get("capacity", 0)) >= 30) == true,
			extra.get("worn", {}), extra.get("food_ages", {}))
	# Older games began with a stone that was not in the bag.
	if int(extra.get("layout", 0)) < 3 and not Inventory.has("rock"):
		Inventory.add_up_to("rock", 1)
	_restore_story(world, extra)
	var crates = extra.get("crates")
	if crates is Array and crates.size() == world.outposts.size():
		for i in crates.size():
			world.outposts.values()[i].load_data(crates[i])
	for entry in data["buildings"]["structures"]:
		if entry is Dictionary:
			_restore_structure(world, entry)
	var dropped = extra.get("dropped")
	if dropped is Array:
		for entry in dropped:
			if entry is Dictionary and entry.get("id") is String and int(entry.get("count", 0)) > 0:
				world.drop_item(entry, _to_vector(entry.get("position"))).waits = true
	var player: Node3D = world.player
	for key in STATS:
		player.set(key, float(data["player"]["stats"][key]))
	var pos := _to_vector(data["player"]["position"])
	pos.y = maxf(pos.y, world.terrain.height_at(pos.x, pos.z) + 0.05)
	player.global_position = pos
	if extra.has("spawn"):
		player.set_spawn(_to_vector(extra["spawn"]))
	player.rotation.y = float(data["player"]["rotation"]["y"])
	player.choose(clampi(int(extra.get("belt", 0)), -1, Inventory.BELT - 1))
	player.refresh_hud()
	if extra.get("night") is Dictionary:
		world.wildlife.load_night(extra["night"])


static func _restore_story(world: Node, extra: Dictionary) -> void:
	if extra.get("journal") is Dictionary:
		world.story.journal.load_data(extra["journal"])
	else:
		world.story.journal.skip_lessons()  # a save from before the story
	var sky = extra.get("weather")
	if sky is Dictionary:
		world.weather.change_to(str(sky.get("state", "clear")), float(sky.get("left", 60.0)))


static func _restore_structure(world: Node, entry: Dictionary) -> void:
	match str(entry.get("type", "")):
		"Piece":
			var id := str(entry.get("piece", ""))
			var cell = entry.get("cell")
			if BuildRules.PIECES.has(id) and cell is Array and cell.size() == 2:
				world.add_piece(BuildRules.entry(id, Vector2i(int(cell[0]), int(cell[1])), int(entry.get("level", 0)),
						int(entry.get("side", 0)), float(entry.get("base", 0.0))), str(entry.get("tier", "Twig")), entry)
		"Wall":
			# The old 3 m cubes are gone; their wood comes back.
			Inventory.add("wood", 10)
		var kind:
			world.add_structure(kind, _to_vector(entry.get("position")), float(entry.get("rotation", 0.0)), entry)


static func _to_dict(v: Vector3) -> Dictionary:
	return {"x": v.x, "y": v.y, "z": v.z}


static func _to_vector(d) -> Vector3:
	if not d is Dictionary:
		return Vector3.ZERO
	return Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0)))


static func _pairs(waiting: Dictionary) -> Array:
	var out := []
	for id in waiting:
		out.append({"id": id, "left": waiting[id]})
	return out


static func _from_pairs(list) -> Dictionary:
	var out := {}
	if list is Array:
		for entry in list:
			if entry is Dictionary and entry.has("id"):
				out[int(entry["id"])] = float(entry.get("left", 0.0))
	return out
