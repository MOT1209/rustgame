class_name LandmarkModels
extends RefCounted
## The big places of the story: the radio tower, the wreck and the mine.

const WOOD := Color(0.66, 0.45, 0.27)
const DARK := Color(0.44, 0.29, 0.18)
const STONE := Color(0.60, 0.59, 0.63)
const STEEL := Color(0.62, 0.66, 0.72)
const CLOTH := Color(0.90, 0.86, 0.76)


static func radio_tower() -> Node3D:
	var b := MeshBuilder.new()
	b.box(Vector3(0, 0.1, 0), Vector3(5.5, 0.5, 5.5), Color(0.62, 0.61, 0.60))
	for k in 6:
		var y0 := 0.3 + k * 2.3
		var w0 := 1.5 - k * 0.21
		var w1 := 1.5 - (k + 1) * 0.21
		var c: Color = Color(0.82, 0.25, 0.20) if k % 2 == 0 else Color(0.92, 0.90, 0.85)
		for i in 4:
			var r := Basis(Vector3.UP, i * PI * 0.5)
			b.limb(r * Vector3(-w0, y0, -w0), r * Vector3(-w1, y0 + 2.3, -w1), 0.10, 0.09, c, 6)
			b.limb(r * Vector3(-w0, y0, -w0), r * Vector3(w1, y0 + 2.3, -w1), 0.05, 0.05, c.darkened(0.1), 5)
			b.limb(r * Vector3(-w1, y0 + 2.3, -w1), r * Vector3(w1, y0 + 2.3, -w1), 0.055, 0.055, c, 5)
	b.limb(Vector3(0, 14.0, 0), Vector3(0, 17.2, 0), 0.07, 0.03, STEEL, 6)
	for s in [[Vector3(-0.9, 10.2, -0.9), 0.75], [Vector3(0.8, 8.0, -1.0), 0.95]]:
		b.cone(s[0], 0.12, s[1], 0.38, 11, Color(0.88, 0.88, 0.86), Basis(Vector3.UP, 0.4 if s[0].x < 0 else -0.3) * Basis(Vector3.RIGHT, -PI * 0.5))
	b.box(Vector3(1.4, 1.4, 1.6), Vector3(2.0, 2.1, 1.7), Color(0.42, 0.50, 0.44))
	b.box(Vector3(1.4, 2.52, 1.6), Vector3(2.3, 0.16, 2.0), Color(0.30, 0.36, 0.33))
	b.box(Vector3(0.38, 1.2, 1.6), Vector3(0.06, 1.6, 0.8), Color(0.25, 0.28, 0.27))
	var n := GameModels.in_node(b, 0.035)
	var g := MeshBuilder.new()
	g.blob(Vector3(0, 17.25, 0), Vector3.ONE * 0.16, Color(1, 0.3, 0.2), 0.0, 0, 1)
	GameModels.glow(n, g, Color(1, 0.1, 0.0), 0.9)
	return n


static func wreck() -> Node3D:
	var b := MeshBuilder.new()
	var hull := Color(0.50, 0.33, 0.21)
	for k in 11:
		var z := -4.6 + k * 0.92
		var w := 1.75 * sqrt(maxf(0.0, 1.0 - pow(absf(z) / 5.2, 2.2))) + 0.12
		for s in [-1.0, 1.0]:
			if (k == 6 or k == 7) and s > 0:
				b.limb(Vector3(0, 0.1, z), Vector3(w * 0.9, 1.1, z), 0.08, 0.06, DARK, 5)
				continue
			for r in 4:
				b.box(Vector3(s * w * (0.62 + r * 0.12), 0.35 + r * 0.46, z), Vector3(0.14, 0.45, 0.95), hull.darkened(0.06 * ((r * 3 + k) % 4)), Basis(Vector3.BACK, -s * (0.50 - r * 0.10)))
		b.box(Vector3(0, 0.12, z), Vector3(w * 1.2, 0.16, 0.92), hull.darkened(0.25))
		if k < 5 and k != 2:
			b.box(Vector3(0, 1.72, z), Vector3(w * 1.85, 0.10, 0.86), WOOD.darkened(0.1 * (k % 2)))
	b.limb(Vector3(0, 0.2, -0.6), Vector3(0.5, 4.9, -0.1), 0.19, 0.15, DARK, 8)
	b.limb(Vector3(-1.35, 3.9, -0.5), Vector3(2.0, 4.35, 0.1), 0.08, 0.07, DARK, 6)
	b.quad(Vector3(-1.2, 3.85, -0.5), Vector3(1.9, 4.28, 0.1), Vector3(1.3, 2.3, 0.35), Vector3(-0.5, 2.0, 0.0), CLOTH.darkened(0.05), Vector3(0, 3, 5))
	b.quad(Vector3(-1.2, 3.85, -0.48), Vector3(1.9, 4.28, 0.12), Vector3(1.3, 2.3, 0.37), Vector3(-0.5, 2.0, 0.02), CLOTH.darkened(0.15), Vector3(0, 3, -5))
	b.limb(Vector3(0, 1.5, -4.7), Vector3(0, 2.5, -6.6), 0.13, 0.05, DARK, 7)
	var n := GameModels.in_node(b, 0.03)
	n.rotation = Vector3(-0.06, 0, 0.16)
	var h := Node3D.new()
	h.add_child(n)
	return h


## An old mine: a timbered mouth and a tunnel that goes ten metres into the
## rock. The opening looks along -Z, the ground is the floor.
static func mine() -> Node3D:
	var b := MeshBuilder.new()
	for ring in 6:
		var z := ring * 2.0
		var wide := 2.7 + 0.35 * sin(ring * 1.3)
		for i in 11:
			var a := PI * i / 10.0
			b.blob(Vector3(cos(a) * wide, sin(a) * 2.7, z), Vector3(1.0, 0.95, 1.35), STONE.darkened(0.04 * (i * 3 % 5) + 0.03 * ring), 0.13, i + ring * 11, 1)
		for i in 7:
			var a := PI * (i + 0.5) / 7.0
			b.blob(Vector3(cos(a) * 4.1, sin(a) * 3.9, z + 1.0), Vector3(1.9, 1.7, 1.9), STONE.darkened(0.06 + 0.05 * (i % 3)), 0.15, i + ring * 7 + 90, 1)
	for i in 5:
		b.blob(Vector3(-2.4 + i * 1.2, 1.5 + 0.5 * (i % 2), 11.6), Vector3(1.3, 2.3, 1.1), STONE.darkened(0.25), 0.14, i + 200, 1)
	for z in [-0.9, 3.0, 7.0]:
		for x in [-1.55, 1.55]:
			b.box(Vector3(x, 1.25, z), Vector3(0.26, 2.5, 0.26), DARK)
		b.box(Vector3(0, 2.50, z), Vector3(3.5, 0.26, 0.30), DARK)
	for x in [-0.45, 0.45]:
		b.box(Vector3(x, 0.06, 3.0), Vector3(0.09, 0.09, 11.0), STEEL.darkened(0.25))
	for i in 15:
		b.box(Vector3(0, 0.02, -2.4 + i * 0.75), Vector3(1.4, 0.07, 0.20), DARK)
	return GameModels.in_node(b, 0.025)


static func ore_cart() -> Node3D:
	var b := MeshBuilder.new()
	b.box(Vector3(0, 0.62, 0), Vector3(1.0, 0.62, 1.2), STEEL.darkened(0.35), Basis.IDENTITY, 1.15)
	for i in 6:
		b.blob(Vector3(-0.25 + 0.25 * (i % 3), 1.0, -0.25 + 0.45 * (i / 3)), Vector3.ONE * 0.24, [STONE, Color(0.80, 0.48, 0.30)][i % 2], 0.15, i, 0)
	for x in [-0.50, 0.40]:
		for z in [-0.35, 0.35]:
			b.cone(Vector3(x, 0.25, z), 0.17, 0.17, 0.10, 9, Color(0.2, 0.2, 0.22), Basis(Vector3.BACK, -PI * 0.5))
	return GameModels.in_node(b, 0.02)
