class_name ItemModels
extends RefCounted
## One small model per item, for the icons and for the hand.

const PACK := "res://assets/models/pack/%s.glb"
const FILES := {
	"torch": "WoodenTorch_Fire", "bandage": "Bandages", "syringe": "FirstAidKit", "campfire": "Bonfire",
	"machete": "Knife", "canned_food": "Can", "water": "WaterBottle_1", "tent": "Tent",
	"backpack": "Backpack",
}
const TIE := Color(0.80, 0.68, 0.45)
const FLINT := Color(0.66, 0.65, 0.70)
const STEEL := Color(0.50, 0.53, 0.58)
const WOOD := BuildingModels.WOOD
const DARK := BuildingModels.DARK
const GOLD := BuildingModels.GOLD

const More := preload("res://scripts/art/more_items.gd")
const Stations := preload("res://scripts/art/station_models.gd")

static var _cache: Dictionary = {}


static func node(id: String) -> Node3D:
	if FILES.has(id):
		return load(PACK % FILES[id]).instantiate()
	match id:
		"stone_hatchet":
			return GameModels.show(GameModels.hatchet(), 0.012)
		"stone":
			return GameModels.show(GameModels.rock(1), 0.03)
		"iron":
			return GameModels.show(GameModels.rock(2, Color(0.80, 0.48, 0.30)), 0.03)
		"sulfur":
			return GameModels.show(GameModels.rock(3, Color(0.95, 0.85, 0.30)), 0.03)
	if Stations.SHOWN.has(id):
		return Stations.node(id)
	if not _cache.has(id):
		var b := MeshBuilder.new()
		_build(b, id)
		_cache[id] = b.build()
	return GameModels.show(_cache[id], 0.012)


static func _build(b: MeshBuilder, id: String) -> void:
	match id:
		"stone_pickaxe":
			b.cone(Vector3(0, -0.35, 0), 0.028, 0.024, 0.80, 6, WOOD)
			for s in [-1.0, 1.0]:
				b.cone(Vector3(0, 0.38, 0), 0.06, 0.0, 0.40, 5, FLINT, Basis(Vector3.RIGHT, s * 1.75))
			for y in [0.31, 0.36, 0.41]:
				b.box(Vector3(0, y, 0), Vector3(0.10, 0.03, 0.13), TIE)
		"hammer":
			b.cone(Vector3(0, -0.35, 0), 0.03, 0.026, 0.68, 6, WOOD)
			b.box(Vector3(0, 0.36, 0), Vector3(0.14, 0.14, 0.30), DARK.lightened(0.12))
			for z in [-0.14, 0.14]:
				b.box(Vector3(0, 0.36, z), Vector3(0.16, 0.16, 0.05), STEEL)
		"spear":
			b.cone(Vector3(0, -0.9, 0), 0.03, 0.028, 1.6, 6, WOOD)
			b.cone(Vector3(0, 0.68, 0), 0.085, 0.0, 0.36, 4, FLINT)
			b.cone(Vector3(0, 0.60, 0), 0.045, 0.045, 0.12, 6, TIE)
		"bow":
			for i in 10:
				var a := -1.15 + i * 0.255
				b.box(Vector3(0, sin(a) * 0.75, -cos(a) * 0.42 + 0.17), Vector3(0.045, 0.21, 0.06),
						WOOD.darkened(0.2 if i in [4, 5] else 0.0), Basis(Vector3.RIGHT, a))
			b.box(Vector3(0, 0, 0.02), Vector3(0.012, 1.36, 0.012), Color(0.95, 0.93, 0.86))
		"furnace":
			b.cone(Vector3.ZERO, 0.62, 0.42, 1.0, 9, GameModels.STONE)
			b.cone(Vector3(0, 1.0, 0), 0.24, 0.20, 0.45, 8, GameModels.STONE.darkened(0.15))
			b.box(Vector3(0, 0.32, 0.50), Vector3(0.52, 0.44, 0.22), GameModels.STONE.darkened(0.65))
			b.blob(Vector3(0, 0.26, 0.60), Vector3(0.18, 0.13, 0.06), Color(1.0, 0.62, 0.18), 0.15, 2)
		"building_plan":
			b.box(Vector3.ZERO, Vector3(0.95, 0.03, 0.7), Color(0.28, 0.50, 0.76))
			for r in [[0.0, -0.18, 0.56, 0.03], [0.0, 0.18, 0.56, 0.03], [-0.28, 0.0, 0.03, 0.38], [0.28, 0.0, 0.03, 0.38], [0.05, 0.0, 0.03, 0.38]]:
				b.box(Vector3(r[0], 0.022, r[1]), Vector3(r[2], 0.012, r[3]), Color(0.93, 0.96, 1))
			b.cone(Vector3(-0.49, 0.03, -0.36), 0.06, 0.06, 0.72, 8, Color(0.36, 0.58, 0.82), Basis(Vector3.RIGHT, PI * 0.5))
		"lock", "codelock":
			b.box(Vector3.ZERO, Vector3(0.5, 0.42, 0.18), GOLD)
			b.box(Vector3(0, -0.02, 0.10), Vector3(0.08, 0.16, 0.03), Color(0.2, 0.17, 0.12))
			for i in 9:
				var a := PI * i / 8.0
				b.box(Vector3(cos(a) * 0.16, 0.24 + sin(a) * 0.18, 0), Vector3(0.07, 0.09, 0.07), STEEL, Basis(Vector3.BACK, a))
		"wooden_box":
			for i in 4:
				b.box(Vector3(0, 0.13 + i * 0.2, 0), Vector3(1.2, 0.19, 0.8), WOOD.darkened(0.07 * (i % 2)))
			b.box(Vector3(0, 0.86, 0), Vector3(1.28, 0.14, 0.88), DARK)
			b.box(Vector3(0, 0.70, 0.42), Vector3(0.16, 0.2, 0.05), GOLD)
			for x in [-0.56, 0.56]:
				b.box(Vector3(x, 0.42, 0.41), Vector3(0.12, 0.84, 0.05), DARK)
		"wooden_door":
			for i in 4:
				b.box(Vector3(-0.43 + i * 0.29, 1.06, 0), Vector3(0.27, 2.08, 0.09), DARK.lightened(0.10 * (i % 2)))
			for y in [0.45, 1.65]:
				b.box(Vector3(0, y, 0.0), Vector3(1.14, 0.14, 0.15), DARK.darkened(0.2))
			b.box(Vector3(0.40, 1.05, 0.0), Vector3(0.14, 0.18, 0.24), GOLD)
		"wood":
			for p in [Vector3(-0.17, 0, 0), Vector3(0.17, 0, 0), Vector3(0, 0.28, 0)]:
				b.cone(p + Vector3(0, 0, -0.45), 0.16, 0.16, 0.9, 9, GameModels.BARK.lightened(0.08), Basis(Vector3.RIGHT, PI * 0.5))
				b.cone(p + Vector3(0, 0, 0.45), 0.13, 0.13, 0.02, 9, Color(0.86, 0.68, 0.45), Basis(Vector3.RIGHT, PI * 0.5))
		"cloth", "leather":
			var c := Color(0.90, 0.86, 0.76) if id == "cloth" else Color(0.55, 0.36, 0.22)
			for i in 3:
				b.box(Vector3(0.02 * i, 0.07 * i, 0), Vector3(0.6 - 0.04 * i, 0.06, 0.42), c.darkened(0.08 * (i % 2)))
		"berry":
			for p in [Vector3(-0.12, 0, 0), Vector3(0.12, 0.02, 0.03), Vector3(0, 0.16, 0)]:
				b.blob(p, Vector3.ONE * 0.13, Color(0.80, 0.18, 0.28), 0.0, 0, 1)
			b.box(Vector3(0.05, 0.31, 0), Vector3(0.18, 0.03, 0.09), Color(0.35, 0.60, 0.25), Basis(Vector3.BACK, 0.4))
		"raw_meat", "cooked_meat":
			b.blob(Vector3.ZERO, Vector3(0.34, 0.12, 0.24), Color(0.80, 0.33, 0.32) if id == "raw_meat" else Color(0.55, 0.30, 0.16), 0.08, 3)
			b.cone(Vector3(0.28, 0, 0), 0.05, 0.05, 0.26, 6, Color(0.93, 0.90, 0.82), Basis(Vector3.BACK, -PI * 0.5))
		"lgf":
			b.box(Vector3(0, 0.3, 0), Vector3(0.5, 0.6, 0.26), Color(0.82, 0.26, 0.20))
			b.box(Vector3(0.12, 0.66, 0), Vector3(0.12, 0.14, 0.12), STEEL)
			b.box(Vector3(-0.10, 0.65, 0), Vector3(0.22, 0.06, 0.08), Color(0.6, 0.18, 0.14))
		"frag", "hqm":
			var c := Color(0.70, 0.76, 0.84) if id == "frag" else Color(0.40, 0.66, 0.86)
			for i in 4:
				b.box(Vector3(-0.15 + 0.1 * i, 0.06 * i, 0.08 * (i % 2)), Vector3(0.36, 0.06, 0.24), c.darkened(0.07 * (i % 3)), Basis(Vector3.UP, i * 0.7))
		"pipe":
			b.cone(Vector3(0, -0.4, 0), 0.07, 0.07, 0.8, 9, STEEL)
			for y in [-0.42, 0.34]:
				b.cone(Vector3(0, y, 0), 0.10, 0.10, 0.10, 9, STEEL.darkened(0.2))
		_ when More.build(b, id):
			pass
		_:
			# Scrap, gears and anything new: a little heap of metal.
			for i in 6:
				b.box(Vector3(cos(i * 1.1) * 0.17, 0.05 * i, sin(i * 1.1) * 0.15), Vector3(0.26, 0.08, 0.16),
						[STEEL, Color(0.62, 0.42, 0.28), Color(0.45, 0.50, 0.55)][i % 3], Basis(Vector3(0.4, 1, 0.2).normalized(), i * 0.9))
