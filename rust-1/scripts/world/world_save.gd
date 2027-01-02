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
const LAYOUT := 2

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
	data["world"]["weather"] = {"id": world.weather.state.id, "left": world.weather.state.left}
	data["world"]["respawns"] = _pairs(world.regrowing)
	for node: Node3D in world.structures():
		var item := {
			"type": node.get_meta("structure"),
			"position": _to_dict(node.position),
			"rotation": node.rotation.y,
		}
		if node.has_method("save_data"):
			item.merge(node.save_data())
		elif node.get("storage") != null:
			item["items"] = node.storage.to_array()
		data["buildings"]["structures"].append(item)
	data["godot"] = {
		"seed": world.world_seed,
		"layout": LAYOUT,
		"backpack": Inventory.capacity > Inventory.BASE_CAPACITY,
		"belt": player.belt_slot,
		"bed": player.has_bed,
		"quests": world.quests.save_data(),
		"places": _places(world),
		"doors": _doors(world),
		"dropped": _dropped(world),
		"wear": Inventory.wear.to_array(),
		"look": player.look,
		"learned": Inventory.learned.keys(),
		"home": _to_dict(player._spawn_pos),
		"loot": _pairs(world.loot_waiting),
	}
	return data


## The part that must be known BEFORE the world is filled.
static func prepare(world: Node, data: Dictionary) -> void:
	var extra: Dictionary = data["godot"]
	world.world_seed = int(extra.get("seed", world.world_seed))
	world.day = int(data["world"]["day"])
	world._time_of_day = fposmod(float(data["time"]) / Config.DAY_LENGTH, 1.0)
	if int(extra.get("layout", 0)) == LAYOUT:
		world.regrowing = _from_pairs(data["world"]["respawns"])
		world.loot_waiting = _from_pairs(extra.get("loot", []))


## The rest, once the world stands.
static func restore(world: Node, data: Dictionary) -> void:
	var extra: Dictionary = data["godot"]
	# Before the belt, a save held the number of slots: 30 was the backpack.
	Inventory.restore(data["inventory"], extra.get("backpack", int(extra.get("capacity", 0)) >= 30) == true, extra.get("wear", []))
	world.player.set_look(extra.get("look", {}))
	for id in extra.get("learned", []):
		Inventory.learned[str(id)] = true
	if extra.has("home"):
		world.player._spawn_pos = _to_vector(extra["home"])
	world.player.has_bed = extra.get("bed", false) == true
	world.weather.state.load_data(data["world"].get("weather"))
	world.quests.load_data(extra.get("quests"))
	var places = extra.get("places", {})
	if places is Dictionary:
		for id in places:
			if world.places.has(id):
				world.places[id].load_data(places[id])
	var doors = extra.get("doors", {})
	if doors is Dictionary:
		for id in doors:
			if world.places.has(id) and world.places[id].door != null:
				world.places[id].door.load_data(doors[id])
	var dropped = extra.get("dropped", [])
	if dropped is Array:
		for entry in dropped:
			if entry is Dictionary:
				world.drop_item(str(entry.get("id", "")), int(entry.get("count", 1)), int(entry.get("wear", 0)),
						_to_vector(entry.get("position")))
	for entry in data["buildings"]["structures"]:
		if entry is Dictionary:
			_restore_structure(world, entry)
	var player: Node3D = world.player
	for key in STATS:
		player.set(key, float(data["player"]["stats"][key]))
	var pos := _to_vector(data["player"]["position"])
	pos.y = maxf(pos.y, world.terrain.height_at(pos.x, pos.z) + 0.05)
	player.global_position = pos
	player.rotation.y = float(data["player"]["rotation"]["y"])
	for place: Node3D in world.places.values():
		place.let_out(player)
	player.choose(clampi(int(extra.get("belt", 0)), -1, Inventory.BELT - 1))
	player.refresh_hud()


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
			var node: Node3D = world.add_structure(kind, _to_vector(entry.get("position")), float(entry.get("rotation", 0.0)), entry.get("items", []))
			if node != null and node.has_method("load_data"):
				node.load_data(entry)
			if kind == "sack":
				world.sack = node


static func _doors(world: Node) -> Dictionary:
	var out := {}
	for id in world.places:
		if world.places[id].door != null:
			out[id] = world.places[id].door.save_data()
	return out


## What was thrown, shot or put down, also what is still in the air.
static func _dropped(world: Node) -> Array:
	var out := []
	for node: Node in world.get_children():
		if node.is_queued_for_deletion():
			continue
		if node.is_in_group("dropped"):
			out.append({"id": node.item_id, "count": node.amount, "wear": node.wear, "position": _to_dict(node.position)})
		elif node.is_in_group("flying"):
			var at: Vector3 = node.position
			at.y = maxf(world.terrain.height_at(at.x, at.z), 0.0)
			out.append({"id": node.item["id"], "count": 1, "wear": int(node.item.get("wear", 0)), "position": _to_dict(at)})
	return out


static func _places(world: Node) -> Dictionary:
	var out := {}
	for id in world.places:
		out[id] = world.places[id].save_data()
	return out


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
