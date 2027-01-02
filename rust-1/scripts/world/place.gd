extends Node3D
## A place worth the trip: the petrol station, the relay with its tower, and
## the laboratory. Building, card door, crates, guards, recycler.

const Crate := preload("res://scripts/world/crate.gd")
const CardDoor := preload("res://scripts/world/card_door.gd")
const Station := preload("res://scripts/world/station.gd")
const Animals := preload("res://scripts/core/animals.gd")
const GUARD_BACK := 600.0

const CONCRETE := Color(0.56, 0.58, 0.54)
const STEEL := Color(0.62, 0.66, 0.72)

var kind := "relay"
## Everything that holds items, in a fixed order: crates first, then machines.
var boxes: Array[Node3D] = []
var door: Node3D
var _back := AABB()  # the room behind the door
var _guards: Array = []  # [place, creature or null, wait]

@onready var world: Node3D = get_parent()


func _ready() -> void:
	match kind:
		"station":
			_crate("station", Vector3(4.4, 0.08, -5.3), 0.0)
			_crate("basic", Vector3(0.2, 0.08, -5.4), 0.0)
			_crate("basic", Vector3(-7.6, 0.08, 1.5), 1.2)
			_machine(Vector3(8.0, 0.08, -3.0), -PI * 0.5)
		"relay":
			_building(8.0, 10.0, CONCRETE, Color(0.40, 0.42, 0.39), "green_card")
			_tower(Vector3(-8.5, 0, 1.0))
			_crate("relay", Vector3(-2.4, 0.15, 4.2), PI)
			_crate("good", Vector3(0.2, 0.15, 4.2), PI)
			_crate("basic", Vector3(5.6, 0.0, 0.5), -PI * 0.5)
			_crate("basic", Vector3(2.9, 0.15, -3.6), -PI * 0.5)
			_machine(Vector3(-5.6, 0, -2.2), PI * 0.5)
			_guards.append([Vector3(2.0, 0.3, -9.0), null, 0.0])
		"lab":
			_building(12.0, 14.0, Color(0.86, 0.88, 0.90), Color(0.20, 0.42, 0.62), "blue_card")
			_crate("best", Vector3(-4.0, 0.15, 6.1), PI)
			_crate("best", Vector3(-1.2, 0.15, 6.1), PI)
			_crate("good", Vector3(5.0, 0.15, 4.0), -PI * 0.5)
			_crate("good", Vector3(4.9, 0.15, -4.6), -PI * 0.5)
			_tanks()
			_guards.append([Vector3(-5.0, 0.3, -11.0), null, 0.0])
			_guards.append([Vector3(6.5, 0.3, -11.5), null, 0.0])
			_guards.append([Vector3(1.0, 0.4, -3.5), null, 0.0])


func _crate(tier: String, at: Vector3, turn: float) -> void:
	var node := Crate.new()
	node.tier = tier
	node.position = at
	node.rotation.y = turn
	add_child(node)
	boxes.append(node)


func _machine(at: Vector3, turn: float) -> void:
	var node := Station.make("recycler")
	node.position = at
	node.rotation.y = turn
	add_child(node)
	boxes.append(node)


## Four walls, a wall across the middle with the card door, and a flat roof.
## The entrance looks towards -z.
func _building(w: float, d: float, color: Color, trim: Color, card: String) -> void:
	var h := 3.3
	var x := w * 0.5
	var z := d * 0.5
	var parts := [
		[Vector3(0, -0.45, 0), Vector3(w + 0.6, 1.2, d + 0.6), color.darkened(0.25)],
		[Vector3(0, h * 0.5, z), Vector3(w, h, 0.3), color],
		[Vector3(-x, h * 0.5, 0), Vector3(0.3, h, d), color.darkened(0.05)],
		[Vector3(x, h * 0.5, 0), Vector3(0.3, h, d), color.darkened(0.05)],
		# The front, with an open entrance 1.8 m wide.
		[Vector3((-x - 2.6) * 0.5, h * 0.5, -z), Vector3(x - 2.6, h, 0.3), color],
		[Vector3((x - 0.8) * 0.5, h * 0.5, -z), Vector3(x + 0.8, h, 0.3), color],
		[Vector3(-1.7, 2.9, -z), Vector3(1.8, 0.8, 0.3), color],
		# The wall across.
		[Vector3((-x + 0.55) * 0.5, h * 0.5, 1.0), Vector3(x + 0.55, h, 0.25), color.darkened(0.08)],
		[Vector3((x + 2.05) * 0.5, h * 0.5, 1.0), Vector3(x - 2.05, h, 0.25), color.darkened(0.08)],
		[Vector3(1.3, 2.85, 1.0), Vector3(1.5, 0.9, 0.25), color.darkened(0.08)],
		[Vector3(0, h + 0.17, 0), Vector3(w + 0.5, 0.34, d + 0.5), trim],
		# A ramp to walk up.
		[Vector3(-1.7, 0.02, -z - 0.9), Vector3(1.8, 0.16, 1.9), color.darkened(0.2), 0.08],
	]
	var b := MeshBuilder.new()
	var body := StaticBody3D.new()
	body.collision_layer = 1
	for p in parts:
		var tilt := Basis(Vector3.RIGHT, -p[3]) if p.size() > 3 else Basis.IDENTITY
		b.box(p[0], p[1], p[2], tilt)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = p[1]
		shape.shape = box
		shape.transform = Transform3D(tilt, p[0])
		body.add_child(shape)
	# Windows and stripes, only to look at.
	for i in 3:
		b.box(Vector3(0.9 + i * 0.95, 2.1, -z - 0.13), Vector3(0.7, 0.55, 0.08), Color(0.13, 0.18, 0.20))
	b.box(Vector3(0, 0.35, -z - 0.14), Vector3(w * 0.98, 0.14, 0.05), trim) if kind == "lab" else b.box(Vector3(2.0, 0.9, -z - 0.14), Vector3(1.5, 0.3, 0.05), Color(0.22, 0.62, 0.34))
	b.box(Vector3(-x + 0.9, 1.05, -z + 1.2), Vector3(1.2, 0.1, 2.0), trim)
	b.box(Vector3(-x + 0.9, 0.55, -z + 1.2), Vector3(1.0, 0.9, 1.7), color.darkened(0.3))
	b.box(Vector3(-x + 0.8, 1.35, -z + 1.0), Vector3(0.08, 0.45, 0.6), Color(0.13, 0.15, 0.17))
	body.add_child(b.node(0.03))
	add_child(body)
	for at in [Vector3(0, 2.9, -z * 0.5), Vector3(0, 2.9, z * 0.55)]:
		var lamp := OmniLight3D.new()
		lamp.position = at
		lamp.omni_range = 9.0
		lamp.light_energy = 0.9
		lamp.light_color = Color(0.85, 0.95, 1.0) if kind == "lab" else Color(1.0, 0.88, 0.62)
		lamp.add_to_group("far_light")
		add_child(lamp)
	_back = AABB(Vector3(-x, -0.5, 1.0), Vector3(w, h + 0.5, z - 1.0))
	door = CardDoor.new()
	door.card = card
	door.position = Vector3(1.3, 0.15, 1.0)
	add_child(door)


func _tower(at: Vector3) -> void:
	var b := MeshBuilder.new()
	var red := Color(0.72, 0.28, 0.18)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			b.cone(Vector3(x * 1.7, -0.4, z * 1.7), 0.13, 0.10, 9.7, 6, red, Basis(Vector3(z, 0, -x).normalized(), -0.155))
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.4, 3.0, 0.4)
			shape.shape = box
			shape.position = Vector3(x * 1.5, 1.4, z * 1.5)
			body.add_child(shape)
	for i in 5:
		var w := 3.2 - i * 0.46
		var y := 1.2 + i * 1.7
		for s in [-1.0, 1.0]:
			b.box(Vector3(0, y, s * w * 0.5), Vector3(w, 0.10, 0.10), red.darkened(0.15))
			b.box(Vector3(s * w * 0.5, y, 0), Vector3(0.10, 0.10, w), red.darkened(0.15))
	b.box(Vector3(0, 9.1, 0), Vector3(2.0, 0.15, 2.0), STEEL.darkened(0.3))
	b.cone(Vector3(0, 9.2, 0), 0.06, 0.03, 2.6, 6, STEEL)
	b.blob(Vector3(0.5, 9.9, -0.7), Vector3(0.75, 0.75, 0.22), Color(0.88, 0.89, 0.88), 0.0, 0, 2)
	body.add_child(b.node(0.03))
	body.position = at
	add_child(body)


## Glowing tanks: where the radiation comes from.
func _tanks() -> void:
	for i in 3:
		var b := MeshBuilder.new()
		b.cone(Vector3.ZERO, 0.45, 0.45, 0.25, 12, STEEL.darkened(0.3))
		b.cone(Vector3(0, 1.9, 0), 0.45, 0.35, 0.3, 12, STEEL.darkened(0.3))
		var g := MeshBuilder.new()
		g.cone(Vector3(0, 0.25, 0), 0.38, 0.38, 1.65, 12, Color(0.45, 0.95, 0.35))
		var tank := Node3D.new()
		tank.add_child(b.node(0.02))
		var glow := MeshInstance3D.new()
		glow.mesh = g.build()
		glow.material_override = MeshBuilder.material(0.0, Color(0.35, 0.95, 0.25), 0.6)
		tank.add_child(glow)
		tank.position = Vector3(1.6 + i * 1.2, 0.15, 6.2)
		add_child(tank)


func _process(delta: float) -> void:
	if not world.wildlife.enabled:
		return
	for guard in _guards:
		if is_instance_valid(guard[1]):
			continue
		if guard[1] != null:
			guard[1] = null
			guard[2] = GUARD_BACK
		guard[2] -= delta
		if guard[2] <= 0.0 and world.player.global_position.distance_to(global_position) > 30.0:
			guard[1] = world.wildlife.spawn(Animals.Type.SCIENTIST, to_global(guard[0]))


## Only the laboratory is poisoned, and most of all behind its door.
func is_radioactive(at: Vector3) -> bool:
	return kind == "lab" and to_local(at).length() < 11.0 and absf(to_local(at).y) < 6.0


## A save from before doors were remembered must not lock anybody in.
func let_out(who: Node3D) -> void:
	if door != null and _back.has_point(to_local(who.global_position)):
		door.let_out()


func save_data() -> Array:
	return boxes.map(func(node: Node3D) -> Dictionary: return node.save_data())


func load_data(list: Variant) -> void:
	if list is Array:
		for i in mini(list.size(), boxes.size()):
			if list[i] is Dictionary:
				if boxes[i].get("kind") == "recycler":
					boxes[i].storage.load_array(list[i].get("items", []))
				boxes[i].load_data(list[i])
