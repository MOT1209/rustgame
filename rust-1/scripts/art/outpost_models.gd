class_name OutpostModels
extends RefCounted
## The locked buildings, their steel door, the crates and the tanks.

const STEEL := Color(0.62, 0.66, 0.72)
const DARK := Color(0.16, 0.17, 0.19)
const HIGH := 3.3
## Where the steel door stands in the wall across the middle.
const DOOR := Vector3(1.3, 0.15, 1.0)


## Four walls, a flat roof, and a wall across the middle with a gap for the
## steel door. The entrance looks along -Z and is always open.
static func building(wide: float, deep: float, color: Color, trim: Color) -> Node3D:
	var b := MeshBuilder.new()
	var x := wide * 0.5
	var z := deep * 0.5
	b.box(Vector3(0, -0.45, 0), Vector3(wide + 0.6, 1.2, deep + 0.6), color.darkened(0.25))
	b.box(Vector3(0, HIGH * 0.5, z), Vector3(wide, HIGH, 0.3), color)
	for side in [-x, x]:
		b.box(Vector3(side, HIGH * 0.5, 0), Vector3(0.3, HIGH, deep), color.darkened(0.05))
	# The front, with an entrance 1.8 m wide and a ramp.
	_wall(b, -x, -2.6, -z, HIGH * 0.5, HIGH, 0.3, color)
	_wall(b, -0.8, x, -z, HIGH * 0.5, HIGH, 0.3, color)
	_wall(b, -2.6, -0.8, -z, 2.9, 0.8, 0.3, color)
	b.box(Vector3(-1.7, 0.02, -z - 0.9), Vector3(1.8, 0.16, 1.9), color.darkened(0.2), Basis(Vector3.RIGHT, -0.08))
	# The wall across.
	_wall(b, -x, DOOR.x - 0.75, DOOR.z, HIGH * 0.5, HIGH, 0.25, color.darkened(0.08))
	_wall(b, DOOR.x + 0.75, x, DOOR.z, HIGH * 0.5, HIGH, 0.25, color.darkened(0.08))
	_wall(b, DOOR.x - 0.75, DOOR.x + 0.75, DOOR.z, 2.92, 0.76, 0.25, color.darkened(0.08))
	b.box(Vector3(0, HIGH + 0.17, 0), Vector3(wide + 0.5, 0.34, deep + 0.5), trim)
	# Windows and a stripe of paint.
	for i in 3:
		b.box(Vector3(0.9 + i * 0.95, 2.1, -z - 0.13), Vector3(0.7, 0.55, 0.08), Color(0.13, 0.18, 0.20))
	b.box(Vector3((x - 0.8) * 0.5, 0.75, -z - 0.14), Vector3(x + 0.8, 0.16, 0.05), trim)
	return GameModels.in_node(b, 0.03)


static func _wall(b: MeshBuilder, from: float, to: float, z: float, y: float, high: float, thick: float, color: Color) -> void:
	b.box(Vector3((from + to) * 0.5, y, z), Vector3(to - from, high, thick), color)


static func door(color: Color) -> Node3D:
	var b := MeshBuilder.new()
	b.box(Vector3(0, 1.2, 0), Vector3(1.5, 2.4, 0.14), color)
	for y in [0.5, 1.9]:
		b.box(Vector3(0, y, 0), Vector3(1.3, 0.08, 0.20), color.darkened(0.3))
	b.box(Vector3(0.5, 1.2, 0), Vector3(0.10, 0.34, 0.26), STEEL.lightened(0.2))
	return GameModels.in_node(b, 0.02)


static func card_reader() -> Node3D:
	var b := MeshBuilder.new()
	b.box(Vector3(-1.05, 1.35, -0.19), Vector3(0.30, 0.42, 0.12), DARK)
	b.box(Vector3(-1.05, 1.20, -0.26), Vector3(0.20, 0.05, 0.03), Color(0.75, 0.68, 0.35))
	return GameModels.in_node(b, 0.015)


static func crate(color: Color) -> Node3D:
	var b := MeshBuilder.new()
	b.box(Vector3(0, 0.35, 0), Vector3(1.2, 0.7, 0.7), color)
	b.box(Vector3(0, 0.74, 0), Vector3(1.26, 0.1, 0.76), color.darkened(0.25))
	for x in [-0.42, 0.42]:
		b.box(Vector3(x, 0.4, 0.36), Vector3(0.1, 0.78, 0.05), Color(0.75, 0.68, 0.35))
	b.box(Vector3(0, 0.56, 0.37), Vector3(0.18, 0.16, 0.05), Color(0.80, 0.78, 0.70))
	return GameModels.in_node(b, 0.02)


## Glowing green: where the radiation comes from.
static func tank() -> Node3D:
	var b := MeshBuilder.new()
	b.cone(Vector3.ZERO, 0.45, 0.45, 0.25, 12, STEEL.darkened(0.3))
	b.cone(Vector3(0, 1.9, 0), 0.45, 0.35, 0.3, 12, STEEL.darkened(0.3))
	var inside := MeshBuilder.new()
	inside.cone(Vector3(0, 0.25, 0), 0.38, 0.38, 1.65, 12, Color(0.45, 0.95, 0.35))
	var node := GameModels.in_node(b, 0.02)
	var glow := MeshInstance3D.new()
	glow.mesh = inside.build()
	glow.material_override = MeshBuilder.material(0.0, Color(0.35, 0.95, 0.25), 0.6)
	node.add_child(glow)
	return node
