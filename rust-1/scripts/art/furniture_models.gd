class_name FurnitureModels
extends RefCounted
## The things that stand in and around the house: benches, fires, bed, farm.

const WOOD := Color(0.66, 0.45, 0.27)
const DARK := Color(0.44, 0.29, 0.18)
const STONE := Color(0.60, 0.59, 0.63)
const STEEL := Color(0.62, 0.66, 0.72)
const GOLD := Color(0.86, 0.72, 0.30)
const CLOTH := Color(0.90, 0.86, 0.76)


static func workbench() -> Node3D:
	var b := MeshBuilder.new()
	b.box(Vector3(0, 0.86, 0), Vector3(1.9, 0.10, 0.85), WOOD)
	for x in [-0.82, 0.82]:
		for z in [-0.32, 0.32]:
			b.box(Vector3(x, 0.41, z), Vector3(0.13, 0.82, 0.13), DARK)
	b.box(Vector3(0, 0.24, 0), Vector3(1.7, 0.07, 0.66), WOOD.darkened(0.15))
	b.box(Vector3(0, 1.38, 0.40), Vector3(1.9, 0.95, 0.06), WOOD.darkened(0.12))
	for x in [-0.90, 0.90]:
		b.box(Vector3(x, 1.38, 0.40), Vector3(0.10, 1.05, 0.10), DARK)
	b.box(Vector3(-0.66, 1.05, -0.16), Vector3(0.22, 0.28, 0.26), STEEL.darkened(0.15))
	b.box(Vector3(-0.66, 1.12, -0.33), Vector3(0.24, 0.13, 0.06), STEEL)
	b.cone(Vector3(0.55, 0.30, 0.0), 0.16, 0.18, 0.30, 9, Color(0.26, 0.46, 0.60))
	b.box(Vector3(-0.35, 0.38, 0), Vector3(0.46, 0.20, 0.36), Color(0.72, 0.28, 0.20))
	b.box(Vector3(0.35, 0.93, -0.05), Vector3(0.50, 0.02, 0.36), Color(0.28, 0.50, 0.76), Basis(Vector3.UP, 0.15))
	var n := GameModels.in_node(b)
	_hang(n, "stone_hatchet", Vector3(-0.50, 1.45, 0.33))
	_hang(n, "hammer", Vector3(0.0, 1.42, 0.33))
	_hang(n, "stone_pickaxe", Vector3(0.52, 1.42, 0.33))
	return n


static func furnace() -> Node3D:
	var b := MeshBuilder.new()
	b.cone(Vector3(0, 0, 0), 1.0, 0.92, 0.18, 10, STONE.darkened(0.2))
	for r in 5:
		var rad := 0.86 - r * 0.085
		for i in 10:
			var a := (i + 0.5 * (r % 2)) * TAU / 10.0
			if r < 3 and cos(a + PI * 0.5) > 0.85:
				continue
			b.box(Vector3(cos(a) * rad, 0.32 + r * 0.27, sin(a) * rad), Vector3(0.26, 0.255, rad * 0.60), STONE.darkened(0.07 * ((i * 3 + r) % 4)), Basis(Vector3.UP, -a) )
	b.cone(Vector3(0, 0.2, 0), 0.72, 0.42, 1.35, 10, STONE.darkened(0.55))
	b.cone(Vector3(0, 1.50, 0), 0.44, 0.30, 0.70, 9, STONE.darkened(0.12))
	b.cone(Vector3(0, 2.18, 0), 0.36, 0.36, 0.12, 9, STONE.darkened(0.3))
	b.box(Vector3(0, 1.00, -0.84), Vector3(0.86, 0.20, 0.26), STONE.lightened(0.1))
	for x in [-0.38, 0.38]:
		b.box(Vector3(x, 0.55, -0.84), Vector3(0.18, 0.74, 0.26), STONE.lightened(0.04))
	var n := GameModels.in_node(b, 0.02)
	var g := MeshBuilder.new()
	g.box(Vector3(0, 0.50, -0.74), Vector3(0.58, 0.62, 0.05), Color(1.0, 0.45, 0.10))
	GameModels.glow(n, g, Color(0.9, 0.3, 0.0), 0.5)
	GameModels.flame(n, Vector3(0, 0.22, -0.84), 1.1)
	return n


static func anvil() -> Node3D:
	var b := MeshBuilder.new()
	b.cone(Vector3.ZERO, 0.36, 0.33, 0.50, 9, Color(0.42, 0.29, 0.19))
	b.cone(Vector3(0, 0.12, 0), 0.37, 0.37, 0.06, 9, STEEL.darkened(0.4))
	b.box(Vector3(0, 0.56, 0), Vector3(0.50, 0.12, 0.30), Color(0.33, 0.35, 0.40))
	b.box(Vector3(0, 0.68, 0), Vector3(0.28, 0.16, 0.18), Color(0.33, 0.35, 0.40))
	b.box(Vector3(0, 0.83, 0), Vector3(0.66, 0.17, 0.28), Color(0.42, 0.45, 0.50))
	b.cone(Vector3(-0.32, 0.83, 0), 0.10, 0.0, 0.34, 7, Color(0.42, 0.45, 0.50), Basis(Vector3.BACK, PI * 0.5))
	var n := GameModels.in_node(b)
	var hm := ItemModels.node("hammer")
	hm.position = Vector3(0.10, 0.99, 0.0)
	hm.rotation = Vector3(PI * 0.5, 0.5, 0)
	hm.scale = Vector3.ONE * 0.8
	n.add_child(hm)
	var g := MeshBuilder.new()
	g.box(Vector3(-0.05, 0.935, -0.07), Vector3(0.40, 0.035, 0.06), Color(1.0, 0.55, 0.15))
	GameModels.glow(n, g, Color(0.9, 0.3, 0.0), 0.6)
	return n


static func bed() -> Node3D:
	var b := MeshBuilder.new()
	for x in [-0.55, 0.55]:
		for z in [-1.0, 1.0]:
			b.box(Vector3(x, 0.30 if z > 0 else 0.45, -z), Vector3(0.12, 0.60 if z > 0 else 0.90, 0.12), DARK)
	b.box(Vector3(0, 0.28, 0), Vector3(1.12, 0.14, 2.0), WOOD)
	b.box(Vector3(0, 0.62, 1.0), Vector3(1.05, 0.42, 0.07), WOOD.darkened(0.08))
	b.box(Vector3(0, 0.42, 0), Vector3(1.04, 0.18, 1.92), CLOTH)
	b.box(Vector3(0, 0.50, -0.26), Vector3(1.12, 0.12, 1.36), Color(0.72, 0.30, 0.22))
	b.box(Vector3(0, 0.565, 0.34), Vector3(1.13, 0.05, 0.22), Color(0.88, 0.80, 0.62))
	b.blob(Vector3(0, 0.57, 0.72), Vector3(0.36, 0.11, 0.20), CLOTH.lightened(0.3), 0.03, 2, 1)
	return GameModels.in_node(b)


static func cooking_pot() -> Node3D:
	var b := MeshBuilder.new()
	for i in 8:
		b.blob(Vector3(cos(i * TAU / 8) * 0.46, 0.06, sin(i * TAU / 8) * 0.46), Vector3(0.16, 0.12, 0.14), STONE.darkened(0.05 * (i % 3)), 0.12, i, 0)
	for i in 4:
		b.limb(Basis(Vector3.UP, i * 0.8) * Vector3(0.38, 0.06, 0), Basis(Vector3.UP, i * 0.8) * Vector3(-0.38, 0.12, 0), 0.055, 0.055, DARK, 6)
	for i in 3:
		b.limb(Basis(Vector3.UP, i * TAU / 3 + 0.5) * Vector3(0.72, 0, 0), Vector3(0, 1.48, 0) + Basis(Vector3.UP, i * TAU / 3 + 0.5) * Vector3(-0.07, 0, 0), 0.035, 0.028, WOOD, 6)
	b.limb(Vector3(0, 1.40, 0), Vector3(0, 0.93, 0), 0.012, 0.012, STEEL, 4)
	b.cone(Vector3(0, 0.50, 0), 0.20, 0.31, 0.30, 11, Color(0.27, 0.28, 0.32))
	b.cone(Vector3(0, 0.79, 0), 0.34, 0.34, 0.05, 11, Color(0.36, 0.38, 0.42))
	b.cone(Vector3(0, 0.805, 0), 0.29, 0.29, 0.045, 11, Color(0.78, 0.42, 0.18))
	for i in 4:
		b.blob(Vector3(cos(i * 1.7) * 0.15, 0.86, sin(i * 1.7) * 0.15), Vector3(0.06, 0.04, 0.05), [Color(0.55, 0.28, 0.16), Color(0.92, 0.60, 0.20)][i % 2], 0.05, i, 0)
	var n := GameModels.in_node(b)
	GameModels.flame(n, Vector3(0, 0.12, 0), 0.95)
	return n


static func rain_collector() -> Node3D:
	var b := MeshBuilder.new()
	b.cone(Vector3(0, 0.05, 0), 0.36, 0.36, 0.80, 12, WOOD)
	for y in [0.12, 0.45, 0.76]:
		b.cone(Vector3(0, y, 0), 0.385, 0.385, 0.06, 12, STEEL.darkened(0.3))
	b.cone(Vector3(0, 0.80, 0), 0.32, 0.32, 0.03, 12, Color(0.25, 0.60, 0.85))
	for x in [-0.72, 0.72]:
		for z in [-0.72, 0.72]:
			b.limb(Vector3(x, 0, z), Vector3(x, 1.75, z), 0.045, 0.040, DARK, 6)
	for i in 4:
		var r := Basis(Vector3.UP, i * PI * 0.5)
		b.quad(r * Vector3(-0.74, 1.72, -0.74), r * Vector3(0.74, 1.72, -0.74), r * Vector3(0.05, 1.20, -0.05), r * Vector3(-0.05, 1.20, -0.05), CLOTH.darkened(0.06 * i), Vector3(0, 0.9, 0))
		b.quad(r * Vector3(-0.74, 1.70, -0.74), r * Vector3(0.74, 1.70, -0.74), r * Vector3(0.05, 1.18, -0.05), r * Vector3(-0.05, 1.18, -0.05), CLOTH.darkened(0.15), Vector3(0, 2.9, 0))
	b.box(Vector3(0, 0.30, -0.40), Vector3(0.06, 0.06, 0.12), GOLD)
	return GameModels.in_node(b)


static func farm() -> Node3D:
	var b := MeshBuilder.new()
	b.box(Vector3(0, 0.16, 0), Vector3(1.9, 0.24, 1.3), Color(0.33, 0.22, 0.15))
	for z in [-0.68, 0.68]:
		b.box(Vector3(0, 0.17, z), Vector3(2.1, 0.34, 0.11), WOOD)
	for x in [-1.0, 1.0]:
		b.box(Vector3(x, 0.17, 0), Vector3(0.11, 0.34, 1.4), WOOD.darkened(0.1))
	for i in 4:
		for k in 3:
			var at := Vector3(-0.68 + i * 0.45, 0.28, -0.40 + k * 0.40)
			for j in 4:
				b.cone(at, 0.045, 0.0, 0.34, 4, Color(0.34, 0.60, 0.26).lightened(0.05 * j), Basis(Vector3.UP, j * 1.6 + i) * Basis(Vector3.RIGHT, 0.55))
			if (i + k) % 2 == 0:
				b.blob(at + Vector3(0, 0.06, 0), Vector3(0.09, 0.08, 0.09), Color(0.95, 0.50, 0.14), 0.05, i, 1)
	return GameModels.in_node(b)


static func drying_rack() -> Node3D:
	var b := MeshBuilder.new()
	for x in [-0.8, 0.8]:
		b.limb(Vector3(x, 0, -0.35), Vector3(x, 1.6, 0.06), 0.045, 0.04, DARK, 6)
		b.limb(Vector3(x, 0, 0.35), Vector3(x, 1.6, -0.06), 0.045, 0.04, DARK, 6)
	for y in [1.42, 0.95]:
		b.limb(Vector3(-0.95, y, 0), Vector3(0.95, y, 0), 0.032, 0.032, WOOD, 6)
	for i in 5:
		b.box(Vector3(-0.60 + i * 0.30, 1.22, 0), Vector3(0.17, 0.34, 0.05), Color(0.66, 0.27, 0.22).darkened(0.1 * (i % 2)), Basis(Vector3.BACK, 0.06 * (i % 3 - 1)))
	b.box(Vector3(0, 0.62, 0), Vector3(1.1, 0.60, 0.03), Color(0.62, 0.42, 0.26), Basis.IDENTITY, 0.85)
	return GameModels.in_node(b)


static func campfire() -> Node3D:
	var b := MeshBuilder.new()
	for i in 8:
		b.blob(Basis(Vector3.UP, i * TAU / 8) * Vector3(0.52, 0.06, 0), Vector3(0.17, 0.13, 0.15), STONE.darkened(0.05 * (i % 3)), 0.12, i, 0)
	for i in 4:
		var turn := Basis(Vector3.UP, i * 0.8)
		b.limb(turn * Vector3(0.42, 0.06, 0), turn * Vector3(-0.42, 0.14, 0), 0.06, 0.06, DARK, 6)
	var n := GameModels.in_node(b)
	GameModels.flame(n, Vector3(0, 0.12, 0), 1.7)
	return n


static func tent() -> Node3D:
	var b := MeshBuilder.new()
	var green := Color(0.45, 0.52, 0.32)
	var top := 2.1
	for s in [-1.0, 1.0]:
		for i in 5:
			var z := -1.5 + i * 0.6
			b.quad(Vector3(s * 1.45, 0, z), Vector3(s * 1.45, 0, z + 0.6), Vector3(0, top, z + 0.6), Vector3(0, top, z), green.darkened(0.08 * (i % 2)), Vector3(0, 0.5, 0))
			b.quad(Vector3(s * 1.40, 0, z), Vector3(s * 1.40, 0, z + 0.6), Vector3(0, top - 0.05, z + 0.6), Vector3(0, top - 0.05, z), green.darkened(0.35), Vector3(s * 3, 2.5, 0))
		b.limb(Vector3(s * 1.1, -0.1, -1.5), Vector3(-s * 0.12, top + 0.25, -1.5), 0.045, 0.035, DARK, 6)
		b.tri(Vector3(s * 1.45, 0, -1.48), Vector3(s * 0.55, 0, -1.55), Vector3(0, top, -1.48), green.lightened(0.10), Vector3(0, 0.7, 1))
	b.tri(Vector3(-1.45, 0, 1.5), Vector3(1.45, 0, 1.5), Vector3(0, top, 1.5), green.darkened(0.12), Vector3(0, 0.7, 0))
	b.limb(Vector3(0, top, -1.7), Vector3(0, top, 1.6), 0.04, 0.04, DARK, 6)
	b.box(Vector3(0.45, 0.10, 0.2), Vector3(0.75, 0.14, 1.9), Color(0.62, 0.32, 0.24))
	return GameModels.in_node(b, 0.02)


## A tool on the board of the workbench.
static func _hang(n: Node3D, id: String, at: Vector3) -> void:
	var tool := ItemModels.node(id)
	tool.position = at
	tool.rotation.y = PI * 0.5
	tool.scale = Vector3.ONE * 0.75
	n.add_child(tool)
