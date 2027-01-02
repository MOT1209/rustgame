class_name FortModels
extends RefCounted
## Wooden defences that stand freely on the ground.

const WOOD := Color(0.66, 0.45, 0.27)
const DARK := Color(0.44, 0.29, 0.18)
const STEEL := Color(0.62, 0.66, 0.72)
const TIE := Color(0.80, 0.68, 0.45)


static func palisade() -> Node3D:
	var b := MeshBuilder.new()
	for i in 9:
		var h := 2.7 + 0.14 * (i * 5 % 4)
		b.cone(Vector3(-1.34 + i * 0.335, 0, 0), 0.172, 0.155, h, 8, WOOD.darkened(0.06 * (i * 5 % 3)))
		b.cone(Vector3(-1.34 + i * 0.335, h, 0), 0.155, 0.0, 0.38, 8, WOOD.lightened(0.14))
	for y in [0.7, 2.0]:
		b.box(Vector3(0, y, 0.19), Vector3(3.0, 0.17, 0.09), DARK)
		b.box(Vector3(0, y, -0.19), Vector3(3.0, 0.10, 0.06), TIE)
	return GameModels.in_node(b)


## Half open, for the picture. In the world the leaves swing (see gate.gd).
static func gate() -> Node3D:
	var n := gate_frame()
	for s in [-1.0, 1.0]:
		var leaf := gate_leaf(s)
		leaf.position.x = s * 1.52
		leaf.rotation.y = s * 0.55
		n.add_child(leaf)
	return n


static func gate_frame() -> Node3D:
	var b := MeshBuilder.new()
	for x in [-1.75, 1.75]:
		b.cone(Vector3(x, 0, 0), 0.24, 0.21, 3.5, 9, DARK)
		b.cone(Vector3(x, 3.5, 0), 0.21, 0.0, 0.42, 9, DARK.lightened(0.15))
	b.box(Vector3(0, 3.20, 0), Vector3(3.9, 0.26, 0.26), DARK)
	return GameModels.in_node(b)


## One leaf; its hinge is at x = 0. side: -1 left, 1 right.
static func gate_leaf(side: float) -> Node3D:
	var b := MeshBuilder.new()
	for i in 5:
		b.box(Vector3(-side * (0.15 + i * 0.29), 1.48, 0), Vector3(0.27, 2.75, 0.10), WOOD.darkened(0.08 * (i % 2)))
	for y in [0.5, 1.5, 2.5]:
		b.box(Vector3(-side * 0.72, y, -0.07), Vector3(1.42, 0.15, 0.06), STEEL.darkened(0.25))
	return GameModels.in_node(b)


static func watchtower() -> Node3D:
	var b := MeshBuilder.new()
	for x in [-1.3, 1.3]:
		for z in [-1.3, 1.3]:
			b.limb(Vector3(x * 1.15, 0, z * 1.15), Vector3(x * 0.92, 6.9, z * 0.92), 0.14, 0.11, DARK, 7)
	for i in 4:
		var r := Basis(Vector3.UP, i * PI * 0.5)
		for y in [0.6, 2.5]:
			b.limb(r * Vector3(-1.38, y, -1.40), r * Vector3(1.30, y + 1.8, -1.32), 0.06, 0.06, WOOD, 6)
		b.box(r * Vector3(0, 5.20, -1.52), Vector3(3.1, 0.14, 0.10), WOOD, r)
		if i != 2:
			for k in 8:
				b.box(r * Vector3(-1.32 + k * 0.377, 4.72, -1.50), Vector3(0.33, 0.95, 0.08), WOOD.darkened(0.07 * (k % 3)), r)
	for k in 8:
		b.box(Vector3(-1.34 + k * 0.383, 4.25, 0), Vector3(0.36, 0.14, 3.1), WOOD.darkened(0.06 * (k % 2)))
	for i in 4:
		var r := Basis(Vector3.UP, i * PI * 0.5)
		b.tri(r * Vector3(-1.9, 6.75, -1.9), r * Vector3(1.9, 6.75, -1.9), Vector3(0, 8.3, 0), Color(0.80, 0.37, 0.20).darkened(0.07 * (i % 2)), Vector3(0, 6.8, 0))
		b.tri(r * Vector3(-1.9, 6.74, -1.9), r * Vector3(1.9, 6.74, -1.9), Vector3(0, 6.74, 0), DARK, Vector3(0, 8, 0))
	for x in [-0.28, 0.28]:
		b.box(Vector3(x, 2.15, 1.72), Vector3(0.09, 4.4, 0.09), DARK, Basis(Vector3.RIGHT, -0.07))
	for y in 11:
		b.box(Vector3(0, 0.3 + y * 0.38, 1.86 - y * 0.027), Vector3(0.56, 0.07, 0.07), WOOD)
	return GameModels.in_node(b, 0.03)


static func spikes() -> Node3D:
	var b := MeshBuilder.new()
	for s in [-1.0, 1.0]:
		b.limb(Vector3(-1.4, 0.10, s * 0.35), Vector3(1.4, 0.10, s * 0.35), 0.09, 0.09, DARK, 7)
	for i in 9:
		var s := 1.0 if i % 2 == 0 else -1.0
		var f := Vector3(-1.25 + i * 0.31, 0.02, 0.30 * s)
		var d := Vector3(0, 0.95, -0.85 * 1.0)
		b.limb(f, f + d * 0.75, 0.085, 0.07, WOOD.darkened(0.05 * (i % 3)), 7)
		b.limb(f + d * 0.74, f + d * 1.15, 0.07, 0.0, WOOD.lightened(0.2), 7)
	return GameModels.in_node(b)


static func bridge() -> Node3D:
	var b := MeshBuilder.new()
	for i in 12:
		b.box(Vector3(0, 0.10 - sin(i / 11.0 * PI) * 0.30 + 0.3, -2.2 + i * 0.40), Vector3(1.5, 0.09, 0.34), WOOD.darkened(0.07 * (i * 5 % 3)))
	for x in [-0.8, 0.8]:
		for z in [-2.35, 2.35]:
			b.cone(Vector3(x, 0, z), 0.10, 0.09, 1.55, 7, DARK)
		for i in 8:
			var z0 := -2.35 + i * 0.5875
			var y0 := 1.40 - sin(i / 8.0 * PI) * 0.35
			var y1 := 1.40 - sin((i + 1) / 8.0 * PI) * 0.35
			b.limb(Vector3(x, y0, z0), Vector3(x, y1, z0 + 0.5875), 0.030, 0.030, TIE, 5)
			if i > 0:
				b.limb(Vector3(x, y0, z0), Vector3(x, 0.35, z0), 0.015, 0.015, TIE, 4)
	return GameModels.in_node(b)
