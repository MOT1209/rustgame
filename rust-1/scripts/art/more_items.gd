extends RefCounted
## The small models of the newer items (see ItemModels for the first ones).

const WOOD := BuildingModels.WOOD
const DARK := BuildingModels.DARK
const TIN := BuildingModels.TIN
const TIE := Color(0.80, 0.68, 0.45)
const CLOTH := Color(0.70, 0.62, 0.47)
const HIDE := Color(0.46, 0.29, 0.18)
const FUR := Color(0.45, 0.46, 0.50)
const STEEL := Color(0.58, 0.62, 0.66)
const YELLOW := Color(0.90, 0.74, 0.20)


static func _shirt(b: MeshBuilder, c: Color) -> void:
	b.box(Vector3(0, 0, 0), Vector3(0.56, 0.66, 0.16), c)
	for x in [-1.0, 1.0]:
		b.box(Vector3(x * 0.40, 0.16, 0), Vector3(0.30, 0.24, 0.15), c.darkened(0.08), Basis(Vector3.BACK, x * -0.6))
	b.box(Vector3(0, 0.32, 0.05), Vector3(0.22, 0.06, 0.12), c.darkened(0.3))


static func _pants(b: MeshBuilder, c: Color) -> void:
	b.box(Vector3(0, 0.28, 0), Vector3(0.50, 0.18, 0.16), c.darkened(0.1))
	for x in [-0.13, 0.13]:
		b.box(Vector3(x, -0.10, 0), Vector3(0.21, 0.62, 0.15), c)


## Returns false when the item has no model here.
static func build(b: MeshBuilder, id: String) -> bool:
	match id:
		"metal_hatchet":
			b.cone(Vector3(0, -0.35, 0), 0.028, 0.024, 0.80, 6, DARK)
			b.box(Vector3(0, 0.36, -0.10), Vector3(0.05, 0.22, 0.22), STEEL, Basis.IDENTITY, 0.8)
			b.box(Vector3(0, 0.36, -0.22), Vector3(0.02, 0.28, 0.06), STEEL.lightened(0.35))
			b.box(Vector3(0, 0.36, 0.05), Vector3(0.07, 0.12, 0.12), STEEL.darkened(0.3))
		"metal_pickaxe":
			b.cone(Vector3(0, -0.35, 0), 0.028, 0.024, 0.80, 6, DARK)
			for s in [-1.0, 1.0]:
				b.cone(Vector3(0, 0.40, 0), 0.05, 0.0, 0.44, 4, STEEL.lightened(0.1), Basis(Vector3.RIGHT, s * 1.72))
			b.box(Vector3(0, 0.39, 0), Vector3(0.09, 0.12, 0.14), STEEL.darkened(0.3))
		"arrow":
			b.cone(Vector3(0, -0.45, 0), 0.016, 0.016, 0.85, 5, WOOD)
			b.cone(Vector3(0, 0.40, 0), 0.045, 0.0, 0.14, 4, Color(0.66, 0.65, 0.70))
			for i in 3:
				b.box(Vector3(0, -0.36, 0) + Basis(Vector3.UP, i * TAU / 3) * Vector3(0.045, 0, 0), Vector3(0.07, 0.16, 0.01), Color(0.92, 0.90, 0.84), Basis(Vector3.UP, -i * TAU / 3))
		"ammo":
			for i in 5:
				b.cone(Vector3(-0.2 + i * 0.1, -0.1, 0.05 * (i % 2)), 0.04, 0.04, 0.16, 7, Color(0.86, 0.68, 0.28))
				b.cone(Vector3(-0.2 + i * 0.1, 0.06, 0.05 * (i % 2)), 0.04, 0.0, 0.10, 7, Color(0.72, 0.42, 0.24))
		"pistol":
			b.box(Vector3(0, 0.10, -0.08), Vector3(0.07, 0.10, 0.46), STEEL.darkened(0.35))
			b.box(Vector3(0, -0.06, 0.10), Vector3(0.065, 0.24, 0.12), DARK, Basis(Vector3.RIGHT, 0.25))
			b.box(Vector3(0, 0.17, -0.28), Vector3(0.02, 0.03, 0.03), STEEL)
		"green_card", "blue_card":
			var c := Color(0.22, 0.62, 0.34) if id == "green_card" else Color(0.20, 0.42, 0.78)
			b.box(Vector3.ZERO, Vector3(0.62, 0.40, 0.03), c)
			b.box(Vector3(-0.17, 0.04, 0.02), Vector3(0.16, 0.13, 0.02), Color(0.90, 0.76, 0.34))
			b.box(Vector3(0, -0.13, 0.02), Vector3(0.54, 0.05, 0.02), Color(0.12, 0.13, 0.15))
		"fuse":
			b.cone(Vector3(0, -0.22, 0), 0.12, 0.12, 0.44, 10, Color(0.88, 0.84, 0.72))
			for y in [-0.30, 0.22]:
				b.cone(Vector3(0, y, 0), 0.14, 0.14, 0.10, 10, Color(0.80, 0.60, 0.30))
		"garage_door":
			for i in 5:
				b.box(Vector3(0, -0.4 + i * 0.2, 0), Vector3(1.1, 0.18, 0.06 + 0.04 * (i % 2)), TIN.darkened(0.08 * (i % 2)))
			b.box(Vector3(0, -0.1, 0.07), Vector3(0.2, 0.06, 0.06), Color(0.78, 0.36, 0.18))
		"cloth_cap":
			b.blob(Vector3.ZERO, Vector3(0.30, 0.22, 0.31), Color(0.60, 0.28, 0.20), 0.05, 1, 2)
			b.box(Vector3(0, -0.06, 0), Vector3(0.56, 0.10, 0.58), Color(0.45, 0.19, 0.14))
		"bandana":
			b.tri(Vector3(-0.35, 0.15, 0), Vector3(0.35, 0.15, 0), Vector3(0, -0.35, 0.10), Color(0.24, 0.36, 0.50), Vector3(0, 0, -1))
			b.box(Vector3(0, 0.15, 0), Vector3(0.72, 0.09, 0.06), Color(0.18, 0.28, 0.40))
		"wolf_hood":
			b.blob(Vector3.ZERO, Vector3(0.32, 0.26, 0.33), FUR, 0.08, 2, 2)
			for x in [-0.18, 0.18]:
				b.cone(Vector3(x, 0.18, 0), 0.09, 0.0, 0.24, 5, FUR.darkened(0.15))
		"cloth_shirt":
			_shirt(b, CLOTH)
		"hide_vest":
			_shirt(b, HIDE)
			for i in 4:
				b.box(Vector3(0, -0.2 + i * 0.13, 0.09), Vector3(0.18, 0.03, 0.03), Color(0.82, 0.72, 0.52))
		"cloth_pants":
			_pants(b, CLOTH.darkened(0.25))
		"hide_pants":
			_pants(b, HIDE.darkened(0.15))
		"leather_gloves":
			for x in [-0.18, 0.18]:
				b.box(Vector3(x, 0, 0), Vector3(0.22, 0.30, 0.10), HIDE)
				b.box(Vector3(x, 0.20, 0), Vector3(0.19, 0.14, 0.08), HIDE.lightened(0.1))
				b.box(Vector3(x - 0.13 * signf(x), 0.05, 0), Vector3(0.08, 0.14, 0.08), HIDE)
		"leather_boots":
			for x in [-0.17, 0.17]:
				b.box(Vector3(x, 0.05, 0), Vector3(0.20, 0.44, 0.22), HIDE.darkened(0.2))
				b.box(Vector3(x, -0.13, 0.14), Vector3(0.20, 0.13, 0.26), HIDE.darkened(0.3))
		"metal_mask":
			b.blob(Vector3.ZERO, Vector3(0.27, 0.34, 0.22), STEEL, 0.0, 0, 2)
			b.box(Vector3(0, 0.05, 0.19), Vector3(0.36, 0.06, 0.08), Color(0.05, 0.05, 0.06))
			b.box(Vector3(0, -0.14, 0.18), Vector3(0.08, 0.22, 0.08), STEEL.darkened(0.25))
			b.box(Vector3(0, 0.30, 0), Vector3(0.07, 0.14, 0.34), Color(0.78, 0.36, 0.18))
		"metal_plate":
			b.box(Vector3.ZERO, Vector3(0.62, 0.66, 0.10), STEEL, Basis.IDENTITY, 1.12)
			for x in [-0.24, 0.24]:
				for y in [-0.24, 0.24]:
					b.box(Vector3(x, y, 0.07), Vector3(0.06, 0.06, 0.04), STEEL.lightened(0.4))
		"hazmat":
			_shirt(b, YELLOW)
			b.blob(Vector3(0, 0.50, 0), Vector3(0.20, 0.22, 0.20), YELLOW, 0.0, 0, 2)
			b.blob(Vector3(0, 0.51, 0.11), Vector3(0.14, 0.11, 0.12), Color(0.16, 0.28, 0.32), 0.0, 0, 2)
		_:
			return false
	return true
