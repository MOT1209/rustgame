class_name Outpost
extends Node3D
## A place worth the trip: the crates at the petrol station, the locked depot
## and the laboratory. What belongs to each is in Outposts.PLACES.

const CrateScript := preload("res://scripts/world/crate.gd")
const DoorScript := preload("res://scripts/world/card_door.gd")

var def: Dictionary = {}
var crates: Array[Node3D] = []
## Null at the station.
var door: Node3D


func setup(kind: String, world: Node3D) -> void:
	def = Outposts.PLACES[kind]
	name = kind.capitalize()
	var at: Vector2 = def["at"]
	position = Vector3(at.x, world.terrain.height_at(at.x, at.y), at.y)
	rotation.y = def["turn"]
	if def.has("size"):
		_build()
	for entry in def["crates"]:
		var crate := CrateScript.new()
		crate.table = entry[0]
		crate.world = world
		crate.position = entry[1]
		crate.rotation.y = entry[2]
		add_child(crate)
		crates.append(crate)


func _build() -> void:
	var size: Vector2 = def["size"]
	var body := StaticBody3D.new()
	var model := OutpostModels.building(size.x, size.y, def["color"], def["trim"])
	body.add_child(model)
	Solids.from_model(body, model)
	add_child(body)
	door = DoorScript.new()
	door.card = def["card"]
	door.position = OutpostModels.DOOR
	add_child(door)
	for z in [-0.25, 0.28]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 2.9, size.y * z)
		lamp.omni_range = 5.0  # stays inside the walls
		lamp.light_energy = 1.2
		lamp.light_color = Color(1.0, 0.90, 0.70)
		lamp.distance_fade_enabled = true
		add_child(lamp)
	if def.has("poison"):
		for i in 3:
			var tank := OutpostModels.tank()
			tank.position = Vector3(1.6 + i * 1.2, 0.15, 6.2)
			add_child(tank)


func is_radioactive(at: Vector3) -> bool:
	var inside := to_local(at)
	return def.has("poison") and Vector2(inside.x, inside.z).length() < def["poison"] and absf(inside.y) < 6.0


func save_data() -> Array:
	return crates.map(func(crate: Node3D) -> Dictionary: return crate.save_data())


func load_data(saved: Variant) -> void:
	if saved is Array and saved.size() == crates.size():
		for i in crates.size():
			if saved[i] is Dictionary:
				crates[i].load_data(saved[i])
