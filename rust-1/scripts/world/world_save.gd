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
const LAYOUT := 1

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
		data["buildings"]["structures"].append({
			"type": node.get_meta("structure"),
			"position": _to_dict(node.position),
			"rotation": node.rotation.y,
			"tier": node.get("tier"),
			"health": node.get("health"),
		})
	data["godot"] = {
		"seed": world.world_seed,
		"layout": LAYOUT,
		"capacity": Inventory.capacity,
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
	for entry in data["buildings"]["structures"]:
		if entry is Dictionary:
			world.add_structure(str(entry.get("type", "")), _to_vector(entry.get("position")),
					float(entry.get("rotation", 0.0)), entry.get("tier"), entry.get("health"))
	Inventory.restore(data["inventory"], int(data["godot"].get("capacity", Inventory.BASE_CAPACITY)))
	var player: Node3D = world.player
	for key in STATS:
		player.set(key, float(data["player"]["stats"][key]))
	var pos := _to_vector(data["player"]["position"])
	pos.y = maxf(pos.y, world.terrain.height_at(pos.x, pos.z) + 0.05)
	player.global_position = pos
	player.rotation.y = float(data["player"]["rotation"]["y"])
	player.refresh_hud()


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
