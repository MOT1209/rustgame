class_name GearModels
extends RefCounted
## Weapons and iron tools. The handle stands upright and the blade looks along -Z.

const WOOD := Color(0.66, 0.45, 0.27)
const DARK := Color(0.44, 0.29, 0.18)
const STEEL := Color(0.62, 0.66, 0.72)
const TIE := Color(0.80, 0.68, 0.45)
const GOLD := Color(0.86, 0.72, 0.30)
const CLOTH := Color(0.90, 0.86, 0.76)


static func club() -> Node3D:
	var b := MeshBuilder.new()
	b.limb(Vector3(0, -0.35, 0), Vector3(0, 0.45, 0), 0.030, 0.085, WOOD, 8)
	for i in 9:
		var t := Basis(Vector3.UP, i * 2.4)
		b.cone(t * Vector3(0, 0.18 + (i % 3) * 0.11, -0.055), 0.018, 0.0, 0.085, 5, STEEL, t * Basis(Vector3.RIGHT, -PI * 0.5))
	for y in [-0.30, -0.24, -0.18]:
		b.cone(Vector3(0, y, 0), 0.042, 0.042, 0.035, 8, TIE)
	return GameModels.in_node(b)


static func sword() -> Node3D:
	var b := MeshBuilder.new()
	b.box(Vector3(0, 0.36, 0), Vector3(0.022, 0.74, 0.085), STEEL.lightened(0.2), Basis.IDENTITY, 0.72)
	b.cone(Vector3(0, 0.73, 0), 0.040, 0.0, 0.12, 4, STEEL.lightened(0.2), Basis.IDENTITY.scaled(Vector3(0.35, 1, 1)))
	b.box(Vector3(0, 0.36, 0), Vector3(0.030, 0.62, 0.022), STEEL.darkened(0.15))
	b.box(Vector3(0, -0.02, 0), Vector3(0.050, 0.045, 0.24), DARK)
	b.cone(Vector3(0, -0.22, 0), 0.026, 0.024, 0.20, 7, Color(0.35, 0.20, 0.13))
	b.blob(Vector3(0, -0.24, 0), Vector3.ONE * 0.038, GOLD, 0.0, 0, 1)
	return GameModels.in_node(b)


## The same handle with an axe blade or with two picks.
static func iron_tool(id: String) -> Node3D:
	var b := MeshBuilder.new()
	b.cone(Vector3(0, -0.38, 0), 0.030, 0.026, 0.86, 7, DARK.lightened(0.1))
	for y in [-0.34, -0.28, -0.22]:
		b.cone(Vector3(0, y, 0), 0.036, 0.036, 0.030, 8, Color(0.50, 0.24, 0.18))
	b.box(Vector3(0, 0.40, 0), Vector3(0.090, 0.13, 0.10), STEEL.darkened(0.2))
	if id == "iron_axe":
		b.box(Vector3(0, 0.40, -0.14), Vector3(0.050, 0.15, 0.20), STEEL)
		b.box(Vector3(0, 0.395, -0.27), Vector3(0.026, 0.30, 0.10), STEEL.lightened(0.25))
		b.cone(Vector3(0, 0.40, 0.04), 0.045, 0.0, 0.18, 5, STEEL, Basis(Vector3.RIGHT, PI * 0.5))
	else:
		for s in [-1.0, 1.0]:
			b.limb(Vector3(0, 0.41, s * 0.03), Vector3(0, 0.37, s * 0.24), 0.050, 0.036, STEEL, 6)
			b.limb(Vector3(0, 0.37, s * 0.23), Vector3(0, 0.25, s * 0.42), 0.036, 0.0, STEEL.lightened(0.2), 6)
	return GameModels.in_node(b)


static func crossbow() -> Node3D:
	var b := MeshBuilder.new()
	b.box(Vector3(0, 0, 0.10), Vector3(0.075, 0.09, 0.90), WOOD)
	b.box(Vector3(0, -0.06, 0.46), Vector3(0.065, 0.16, 0.24), DARK)
	b.box(Vector3(0, -0.12, 0.16), Vector3(0.05, 0.15, 0.06), DARK, Basis(Vector3.RIGHT, 0.3))
	for s in [-1.0, 1.0]:
		b.limb(Vector3(0, 0.02, -0.30), Vector3(s * 0.26, 0.02, -0.27), 0.032, 0.026, STEEL, 6)
		b.limb(Vector3(s * 0.25, 0.02, -0.27), Vector3(s * 0.44, 0.02, -0.12), 0.026, 0.015, STEEL, 6)
		b.limb(Vector3(s * 0.43, 0.03, -0.12), Vector3(0, 0.05, 0.12), 0.007, 0.007, CLOTH, 4)
	b.limb(Vector3(0, 0.065, 0.12), Vector3(0, 0.065, -0.44), 0.011, 0.011, TIE, 5)
	b.cone(Vector3(0, 0.065, -0.43), 0.030, 0.0, 0.10, 4, STEEL.lightened(0.2), Basis(Vector3.RIGHT, -PI * 0.5))
	return GameModels.in_node(b, 0.008)


static func shield() -> Node3D:
	var b := MeshBuilder.new()
	b.cone(Vector3(0, 0, 0), 0.42, 0.40, 0.06, 12, WOOD, Basis(Vector3.RIGHT, -PI * 0.5))
	for i in 5:
		b.box(Vector3(-0.28 + i * 0.14, 0, -0.064), Vector3(0.125, 0.76 - absf(i - 2) * 0.13, 0.02), WOOD.darkened(0.09 * (i % 2)))
	for i in 12:
		b.box(Vector3(cos(i * TAU / 12) * 0.40, sin(i * TAU / 12) * 0.40, -0.03), Vector3(0.07, 0.215, 0.10), STEEL.darkened(0.1), Basis(Vector3.BACK, i * TAU / 12))
	b.blob(Vector3(0, 0, -0.08), Vector3(0.11, 0.11, 0.07), STEEL.lightened(0.1), 0.0, 0, 1)
	return GameModels.in_node(b)


static func machete() -> Node3D:
	var b := MeshBuilder.new()
	b.box(Vector3(0, 0.34, -0.02), Vector3(0.022, 0.62, 0.10), STEEL.lightened(0.15), Basis(Vector3.RIGHT, -0.05), 1.25)
	b.box(Vector3(0, 0.34, -0.075), Vector3(0.012, 0.60, 0.03), STEEL.lightened(0.35), Basis(Vector3.RIGHT, -0.05), 1.0)
	b.cone(Vector3(0, -0.20, 0), 0.034, 0.030, 0.24, 7, DARK)
	b.box(Vector3(0, 0.03, 0), Vector3(0.05, 0.03, 0.10), STEEL.darkened(0.3))
	return GameModels.in_node(b, 0.012)


static func pistol() -> Node3D:
	var b := MeshBuilder.new()
	b.box(Vector3(0, 0.05, -0.08), Vector3(0.050, 0.075, 0.34), STEEL.darkened(0.35))
	b.box(Vector3(0, 0.095, -0.08), Vector3(0.036, 0.025, 0.32), STEEL.darkened(0.15))
	b.box(Vector3(0, -0.06, 0.05), Vector3(0.046, 0.18, 0.085), DARK, Basis(Vector3.RIGHT, 0.25))
	b.box(Vector3(0, -0.01, -0.04), Vector3(0.014, 0.05, 0.07), STEEL.darkened(0.4))
	b.box(Vector3(0, 0.115, -0.23), Vector3(0.012, 0.02, 0.02), STEEL)
	return GameModels.in_node(b, 0.008)


## Lies along -Z, the way it flies.
static func arrow() -> Node3D:
	var b := MeshBuilder.new()
	b.limb(Vector3(0, 0, 0.36), Vector3(0, 0, -0.34), 0.012, 0.012, TIE, 5)
	b.cone(Vector3(0, 0, -0.33), 0.032, 0.0, 0.12, 4, STEEL, Basis(Vector3.RIGHT, -PI * 0.5))
	for i in 3:
		var turn := Basis(Vector3.BACK, i * TAU / 3.0)
		b.box(turn * Vector3(0, 0.035, 0.29), Vector3(0.006, 0.055, 0.16), CLOTH, turn)
	return GameModels.in_node(b, 0.006)


static func torch() -> Node3D:
	var b := MeshBuilder.new()
	b.cone(Vector3(0, -0.35, 0), 0.030, 0.042, 0.70, 7, WOOD)
	b.cone(Vector3(0, 0.30, 0), 0.062, 0.072, 0.16, 8, CLOTH.darkened(0.45))
	var n := GameModels.in_node(b, 0.012)
	GameModels.flame(n, Vector3(0, 0.44, 0), 0.75)
	return n
