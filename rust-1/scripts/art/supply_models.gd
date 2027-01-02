class_name SupplyModels
extends RefCounted
## Food, medicine and the small things that lie in the bag.

const RED := Color(0.80, 0.22, 0.20)
const WHITE := Color(0.95, 0.94, 0.90)
const STEEL := Color(0.62, 0.66, 0.72)
const WOOD := Color(0.66, 0.45, 0.27)
const DARK := Color(0.44, 0.29, 0.18)
const CLOTH := Color(0.90, 0.86, 0.76)
const GREEN := Color(0.38, 0.62, 0.28)
const ORANGE := Color(0.95, 0.50, 0.14)
const LYING := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))  # a cone along Z


static func bandage(b: MeshBuilder) -> void:
	b.cone(Vector3(0, 0, -0.14), 0.17, 0.17, 0.28, 12, WHITE, LYING)
	b.cone(Vector3(0, 0, 0.135), 0.07, 0.07, 0.02, 9, WHITE.darkened(0.25), LYING)
	b.box(Vector3(0.20, -0.155, 0), Vector3(0.34, 0.025, 0.28), WHITE.darkened(0.06))
	b.box(Vector3(0, 0.172, 0), Vector3(0.10, 0.012, 0.035), RED)
	b.box(Vector3(0, 0.172, 0), Vector3(0.035, 0.012, 0.10), RED)


static func syringe(b: MeshBuilder) -> void:
	b.cone(Vector3(0, -0.16, 0), 0.065, 0.065, 0.32, 9, Color(0.75, 0.90, 0.96))
	b.cone(Vector3(0, -0.14, 0), 0.069, 0.069, 0.17, 9, RED)
	b.cone(Vector3(0, -0.34, 0), 0.006, 0.014, 0.19, 5, STEEL)
	b.cone(Vector3(0, 0.15, 0), 0.10, 0.10, 0.025, 9, WHITE)
	b.cone(Vector3(0, 0.17, 0), 0.022, 0.022, 0.16, 6, STEEL)
	b.cone(Vector3(0, 0.32, 0), 0.06, 0.06, 0.025, 8, WHITE)


static func canned_food(b: MeshBuilder) -> void:
	b.cone(Vector3(0, -0.20, 0), 0.17, 0.17, 0.40, 14, STEEL)
	b.cone(Vector3(0, -0.13, 0), 0.176, 0.176, 0.26, 14, RED)
	for y in [-0.20, 0.17]:
		b.cone(Vector3(0, y, 0), 0.185, 0.185, 0.03, 14, STEEL.lightened(0.15))
	b.blob(Vector3(0, 0, 0.172), Vector3(0.09, 0.075, 0.02), ORANGE.lightened(0.15), 0.0, 0, 1)


static func water(b: MeshBuilder) -> void:
	var blue := Color(0.42, 0.72, 0.90)
	b.cone(Vector3(0, -0.28, 0), 0.13, 0.13, 0.36, 11, blue)
	b.cone(Vector3(0, 0.08, 0), 0.13, 0.05, 0.12, 11, blue.lightened(0.15))
	b.cone(Vector3(0, 0.20, 0), 0.055, 0.055, 0.06, 9, Color(0.18, 0.36, 0.66))
	b.cone(Vector3(0, -0.16, 0), 0.136, 0.136, 0.15, 11, WHITE)


static func backpack(b: MeshBuilder) -> void:
	var green := Color(0.42, 0.45, 0.26)
	b.box(Vector3.ZERO, Vector3(0.44, 0.56, 0.26), green, Basis.IDENTITY, 0.88)
	b.box(Vector3(0, 0.29, 0.01), Vector3(0.44, 0.09, 0.30), green.darkened(0.2))
	b.box(Vector3(0, -0.10, 0.17), Vector3(0.30, 0.24, 0.10), green.lightened(0.08))
	b.cone(Vector3(-0.27, 0.40, 0), 0.085, 0.085, 0.54, 10, Color(0.70, 0.60, 0.42), Basis(Vector3.BACK, -PI * 0.5))
	for x in [-0.12, 0.12]:
		b.box(Vector3(x, 0.10, 0.155), Vector3(0.045, 0.36, 0.02), DARK)


static func feather(b: MeshBuilder) -> void:
	b.limb(Vector3(0, -0.32, 0), Vector3(0.04, 0.34, 0), 0.012, 0.005, CLOTH.darkened(0.2), 5)
	for i in 8:
		var wide := 0.05 + 0.055 * sin((i + 1) / 9.0 * PI)
		for s in [-1.0, 1.0]:
			b.box(Vector3(s * wide * 0.55 + i * 0.004, -0.08 + i * 0.055, 0), Vector3(wide, 0.05, 0.012),
					Color(0.74, 0.40, 0.20).lightened(0.06 * i), Basis(Vector3.BACK, s * 0.5))


static func egg(b: MeshBuilder) -> void:
	for p in [Vector3(-0.13, 0, 0), Vector3(0.13, 0, 0.04)]:
		b.blob(p, Vector3(0.115, 0.15, 0.115), Color(0.96, 0.88, 0.76), 0.0, 0, 2)


static func jerky(b: MeshBuilder) -> void:
	for i in 3:
		b.box(Vector3(-0.15 + i * 0.15, 0.02 * i, 0), Vector3(0.12, 0.5, 0.05), Color(0.50, 0.20, 0.15).darkened(0.1 * (i % 2)),
				Basis(Vector3.BACK, 0.15 * (i - 1)))


static func carrot(b: MeshBuilder) -> void:
	b.cone(Vector3(0, 0.12, 0), 0.11, 0.015, 0.48, 9, ORANGE, Basis(Vector3.RIGHT, PI))
	for i in 5:
		b.cone(Vector3(0, 0.10, 0), 0.035, 0.0, 0.30, 4, GREEN.lightened(0.04 * i), Basis(Vector3.UP, i * 1.25) * Basis(Vector3.RIGHT, 0.35))


static func seeds(b: MeshBuilder) -> void:
	b.blob(Vector3(0, -0.02, 0), Vector3(0.24, 0.20, 0.20), CLOTH.darkened(0.12), 0.05, 2, 1)
	b.cone(Vector3(0, 0.14, 0), 0.09, 0.15, 0.10, 9, CLOTH.darkened(0.2))
	for i in 7:
		b.blob(Vector3(-0.24 + i * 0.08, -0.19, 0.20 + 0.03 * (i % 3)), Vector3(0.028, 0.018, 0.02), Color(0.62, 0.45, 0.22), 0.0, 0, 0)


static func stew(b: MeshBuilder) -> void:
	b.cone(Vector3(0, -0.14, 0), 0.15, 0.30, 0.22, 12, WOOD)
	b.cone(Vector3(0, 0.07, 0), 0.265, 0.265, 0.02, 12, Color(0.78, 0.42, 0.18))
	for i in 5:
		b.blob(Vector3(cos(i * 1.3) * 0.13, 0.10, sin(i * 1.3) * 0.13), Vector3(0.06, 0.035, 0.05), [Color(0.55, 0.28, 0.16), ORANGE, GREEN][i % 3], 0.05, i, 0)
	b.limb(Vector3(0.12, 0.08, 0), Vector3(0.38, 0.32, 0.05), 0.02, 0.025, DARK, 6)


static func map(b: MeshBuilder) -> void:
	b.box(Vector3.ZERO, Vector3(0.90, 0.03, 0.66), Color(0.88, 0.78, 0.55))
	b.blob(Vector3(0.02, 0.01, 0), Vector3(0.30, 0.02, 0.23), GREEN.lightened(0.15), 0.15, 4, 1)
	b.box(Vector3(0.18, 0.035, 0.06), Vector3(0.12, 0.01, 0.03), RED, Basis(Vector3.UP, 0.8))
	b.box(Vector3(0.18, 0.035, 0.06), Vector3(0.12, 0.01, 0.03), RED, Basis(Vector3.UP, -0.8))
	for z in [-0.33, 0.33]:
		b.cone(Vector3(-0.47, 0.02, z), 0.045, 0.045, 0.94, 8, Color(0.76, 0.62, 0.40), Basis(Vector3.BACK, -PI * 0.5))


static func compass(b: MeshBuilder) -> void:
	b.cone(Vector3(0, -0.05, 0), 0.30, 0.30, 0.09, 16, Color(0.86, 0.72, 0.30))
	b.cone(Vector3(0, 0.035, 0), 0.25, 0.25, 0.015, 16, WHITE)
	b.cone(Vector3(0, 0.06, 0), 0.035, 0.0, 0.21, 4, RED, Basis(Vector3.RIGHT, -PI * 0.5))
	b.cone(Vector3(0, 0.06, 0), 0.035, 0.0, 0.21, 4, Color(0.25, 0.28, 0.34), Basis(Vector3.RIGHT, PI * 0.5))


static func radio_cable(b: MeshBuilder) -> void:
	for i in 14:
		var a := i * TAU / 14.0
		for ring in 3:
			b.limb(Vector3(cos(a) * 0.28, ring * 0.06 - 0.06, sin(a) * 0.28), Vector3(cos(a + 0.45) * 0.28, ring * 0.06 - 0.06, sin(a + 0.45) * 0.28),
					0.035, 0.035, Color(0.16, 0.17, 0.20).lightened(0.05 * ring), 6)
	b.limb(Vector3(0.28, 0.06, 0), Vector3(0.46, 0.10, 0.12), 0.035, 0.035, Color(0.16, 0.17, 0.20), 6)
	b.cone(Vector3(0.44, 0.07, 0.10), 0.05, 0.05, 0.12, 8, Color(0.86, 0.72, 0.30), Basis(Vector3.BACK, -1.2))


static func generator(b: MeshBuilder) -> void:
	b.box(Vector3(0, -0.02, 0), Vector3(0.70, 0.34, 0.42), Color(0.85, 0.62, 0.18))
	for x in [-0.37, 0.37]:
		b.box(Vector3(x, 0.02, 0), Vector3(0.045, 0.56, 0.50), Color(0.24, 0.25, 0.28))
	b.box(Vector3(0, 0.29, 0), Vector3(0.78, 0.045, 0.05), Color(0.24, 0.25, 0.28))
	b.cone(Vector3(0.10, 0, 0.20), 0.14, 0.14, 0.06, 12, Color(0.30, 0.32, 0.36), LYING)
	b.box(Vector3(-0.18, 0.18, 0), Vector3(0.20, 0.08, 0.24), RED)


static func amplifier(b: MeshBuilder) -> void:
	b.box(Vector3.ZERO, Vector3(0.62, 0.36, 0.30), Color(0.32, 0.40, 0.36))
	b.box(Vector3(-0.14, 0.04, 0.155), Vector3(0.24, 0.16, 0.02), Color(0.55, 0.90, 0.60))
	for i in 3:
		b.cone(Vector3(0.10 + i * 0.09, 0.05, 0.15), 0.032, 0.032, 0.04, 8, [RED, ORANGE, WHITE][i], LYING)
	for x in [-0.20, 0.0, 0.20]:
		b.cone(Vector3(x, 0.18, 0), 0.05, 0.045, 0.16, 8, Color(0.95, 0.75, 0.45))
	b.limb(Vector3(0.28, 0.16, 0), Vector3(0.36, 0.52, 0), 0.012, 0.008, STEEL, 5)


static func ammo(b: MeshBuilder) -> void:
	for i in 5:
		var at := Vector3(-0.2 + i * 0.1, -0.1, 0.05 * (i % 2))
		b.cone(at, 0.04, 0.04, 0.16, 7, Color(0.86, 0.68, 0.28))
		b.cone(at + Vector3(0, 0.16, 0), 0.04, 0.0, 0.10, 7, Color(0.72, 0.42, 0.24))


static func green_card(b: MeshBuilder) -> void:
	_card(b, Color(0.22, 0.62, 0.34))


static func blue_card(b: MeshBuilder) -> void:
	_card(b, Color(0.20, 0.42, 0.78))


static func _card(b: MeshBuilder, color: Color) -> void:
	b.box(Vector3.ZERO, Vector3(0.62, 0.40, 0.03), color)
	b.box(Vector3(-0.17, 0.04, 0.02), Vector3(0.16, 0.13, 0.02), Color(0.90, 0.76, 0.34))
	b.box(Vector3(0, -0.13, 0.02), Vector3(0.54, 0.05, 0.02), Color(0.12, 0.13, 0.15))


static func fuse(b: MeshBuilder) -> void:
	b.cone(Vector3(0, -0.22, 0), 0.12, 0.12, 0.44, 10, CLOTH)
	for y in [-0.30, 0.22]:
		b.cone(Vector3(0, y, 0), 0.14, 0.14, 0.10, 10, Color(0.80, 0.60, 0.30))
