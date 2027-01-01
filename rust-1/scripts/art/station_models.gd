extends RefCounted
## The look and the collision boxes of everything placed in a house or a camp.

const WOOD := BuildingModels.WOOD
const DARK := BuildingModels.DARK
const TIN := BuildingModels.TIN
const STONE := BuildingModels.STONE
## What also is an item in the bag.
const SHOWN := ["furnace", "workbench", "workbench2", "research_table", "bed", "shelf", "lantern", "rug", "high_fence", "fence_gate"]
const ORANGE := Color(0.78, 0.36, 0.18)

static var _cache: Dictionary = {}


static func node(kind: String) -> Node3D:
	if not _cache.has(kind):
		var b := MeshBuilder.new()
		_build(b, kind)
		_cache[kind] = b.build()
	return GameModels.show(_cache[kind], 0.02)


## [centre, size] boxes.
static func shapes(kind: String) -> Array:
	match kind:
		"furnace": return [[Vector3(0, 0.55, 0), Vector3(1.15, 1.1, 1.15)]]
		"recycler": return [[Vector3(0, 0.75, 0), Vector3(1.8, 1.5, 1.1)]]
		"workbench", "workbench2": return [[Vector3(0, 0.5, 0), Vector3(1.9, 1.0, 0.8)], [Vector3(0, 1.4, -0.36), Vector3(1.9, 0.9, 0.08)]]
		"research_table": return [[Vector3(0, 0.5, 0), Vector3(1.6, 1.0, 0.8)]]
		"bed": return [[Vector3(0, 0.22, 0), Vector3(1.1, 0.44, 2.1)]]
		"shelf": return [[Vector3(0, 0.95, 0), Vector3(1.6, 1.9, 0.45)]]
		"lantern": return [[Vector3(0, 0.25, 0), Vector3(0.3, 0.5, 0.3)]]
		"rug": return [[Vector3(0, 0.02, 0), Vector3(1.8, 0.04, 1.2)]]
		"sack": return [[Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 0.7)]]
		"high_fence": return [[Vector3(0, 2.1, 0), Vector3(5.8, 4.2, 0.6)]]
		"fence_gate": return [[Vector3(-1.75, 2.0, 0), Vector3(0.5, 4.0, 0.5)], [Vector3(1.75, 2.0, 0), Vector3(0.5, 4.0, 0.5)], [Vector3(0, 3.7, 0), Vector3(3.9, 0.5, 0.5)]]
	return []


static func _logs(b: MeshBuilder, from: float, count: int, high: float) -> void:
	for i in count:
		var x := from + i * 0.65
		var h := high + 0.25 * (i % 2)
		b.cone(Vector3(x, -0.4, 0), 0.30, 0.26, h + 0.4, 8, WOOD.darkened(0.08 * (i % 3)))
		b.cone(Vector3(x, h, 0), 0.26, 0.0, 0.6, 8, WOOD.lightened(0.15))


static func _legs(b: MeshBuilder, w: float, d: float, h: float, color: Color) -> void:
	for x in [-w, w]:
		for z in [-d, d]:
			b.box(Vector3(x, h * 0.5, z), Vector3(0.10, h, 0.10), color)


static func _build(b: MeshBuilder, kind: String) -> void:
	match kind:
		"furnace":
			b.cone(Vector3.ZERO, 0.62, 0.42, 1.0, 9, GameModels.STONE)
			b.cone(Vector3(0, 1.0, 0), 0.24, 0.20, 0.45, 8, GameModels.STONE.darkened(0.15))
			b.box(Vector3(0, 0.32, 0.50), Vector3(0.52, 0.44, 0.22), GameModels.STONE.darkened(0.65))
		"recycler":
			b.box(Vector3(0, 0.65, 0), Vector3(1.8, 1.3, 1.1), Color(0.34, 0.46, 0.36))
			b.box(Vector3(-0.3, 1.45, 0), Vector3(0.9, 0.35, 0.8), Color(0.28, 0.38, 0.30), Basis.IDENTITY, 1.25)
			b.box(Vector3(0.62, 0.95, 0.57), Vector3(0.34, 0.34, 0.06), ORANGE)
			b.box(Vector3(-0.35, 0.45, 0.57), Vector3(0.8, 0.45, 0.06), Color(0.12, 0.13, 0.14))
			for x in [-0.7, 0.7]:
				b.box(Vector3(x, 1.34, 0), Vector3(0.1, 0.1, 1.14), TIN)
		"workbench", "workbench2":
			var second := kind == "workbench2"
			var top := TIN.darkened(0.15) if second else WOOD
			b.box(Vector3(0, 0.90, 0), Vector3(1.9, 0.12, 0.8), top)
			b.box(Vector3(0, 0.35, 0), Vector3(1.7, 0.06, 0.6), DARK)
			_legs(b, 0.85, 0.32, 0.88, TIN.darkened(0.35) if second else DARK)
			b.box(Vector3(0, 1.45, -0.36), Vector3(1.9, 0.9, 0.06), (TIN if second else WOOD).darkened(0.2))
			b.box(Vector3(0.55, 1.04, 0.1), Vector3(0.34, 0.18, 0.24), ORANGE if second else TIN)
			b.box(Vector3(0.30, 1.10, 0.1), Vector3(0.16, 0.09, 0.12), TIN.darkened(0.2))
			for i in 4:
				b.box(Vector3(-0.5 + i * 0.28, 1.5, -0.31), Vector3(0.05, 0.42, 0.04), [TIN, ORANGE, STONE, TIN][i])
				b.box(Vector3(-0.5 + i * 0.28, 1.72, -0.31), Vector3(0.16, 0.08, 0.05), TIN.darkened(0.25))
			b.box(Vector3(-0.5, 0.97, 0.1), Vector3(0.5, 0.02, 0.36), Color(0.28, 0.50, 0.76))
			if second:
				b.cone(Vector3(-0.05, 0.96, 0.0), 0.07, 0.07, 0.5, 8, TIN.darkened(0.3))
				b.cone(Vector3(-0.05, 0.96, 0.18), 0.025, 0.012, 0.3, 6, TIN)
		"research_table":
			b.box(Vector3(0, 0.90, 0), Vector3(1.6, 0.10, 0.8), WOOD.darkened(0.1))
			_legs(b, 0.7, 0.32, 0.88, TIN.darkened(0.3))
			b.box(Vector3(-0.35, 0.97, 0.05), Vector3(0.6, 0.03, 0.45), Color(0.28, 0.50, 0.76))
			b.box(Vector3(0.45, 1.15, -0.1), Vector3(0.45, 0.4, 0.35), TIN.darkened(0.2))
			b.box(Vector3(0.45, 1.17, 0.09), Vector3(0.34, 0.26, 0.03), Color(0.30, 0.85, 0.55))
			b.cone(Vector3(0.05, 0.95, -0.25), 0.03, 0.03, 0.55, 6, TIN)
			b.cone(Vector3(0.05, 1.45, -0.20), 0.14, 0.05, 0.14, 8, ORANGE)
		"bed":
			b.box(Vector3(0, 0.16, 0), Vector3(1.1, 0.14, 2.1), DARK)
			_legs(b, 0.5, 0.98, 0.2, DARK)
			b.box(Vector3(0, 0.30, 0.02), Vector3(1.0, 0.18, 1.98), Color(0.86, 0.82, 0.72))
			b.box(Vector3(0, 0.36, 0.35), Vector3(1.06, 0.12, 1.32), Color(0.62, 0.26, 0.20))
			b.box(Vector3(0, 0.44, -0.72), Vector3(0.7, 0.14, 0.36), Color(0.95, 0.93, 0.86))
			b.box(Vector3(0, 0.45, -1.02), Vector3(1.1, 0.7, 0.08), WOOD)
		"shelf":
			for x in [-0.76, 0.76]:
				b.box(Vector3(x, 0.95, 0), Vector3(0.08, 1.9, 0.45), DARK)
			for i in 4:
				b.box(Vector3(0, 0.1 + i * 0.58, 0), Vector3(1.5, 0.07, 0.45), WOOD.darkened(0.06 * (i % 2)))
			b.box(Vector3(-0.4, 0.30, 0), Vector3(0.45, 0.32, 0.3), ORANGE)
			b.box(Vector3(0.35, 0.86, 0), Vector3(0.5, 0.28, 0.3), Color(0.34, 0.46, 0.36))
			b.cone(Vector3(-0.35, 1.30, 0), 0.11, 0.11, 0.28, 8, TIN)
		"lantern":
			b.cone(Vector3.ZERO, 0.14, 0.11, 0.09, 8, TIN.darkened(0.35))
			b.cone(Vector3(0, 0.09, 0), 0.09, 0.09, 0.22, 8, Color(1.0, 0.85, 0.45))
			b.cone(Vector3(0, 0.31, 0), 0.13, 0.04, 0.12, 8, TIN.darkened(0.35))
			b.box(Vector3(0, 0.50, 0), Vector3(0.14, 0.03, 0.03), TIN)
		"rug":
			b.box(Vector3(0, 0.02, 0), Vector3(1.8, 0.04, 1.2), Color(0.62, 0.26, 0.20))
			b.box(Vector3(0, 0.035, 0), Vector3(1.5, 0.03, 0.9), Color(0.82, 0.70, 0.48))
			b.box(Vector3(0, 0.05, 0), Vector3(0.9, 0.02, 0.5), Color(0.30, 0.40, 0.44))
		"sack":
			b.blob(Vector3(0, 0.28, 0), Vector3(0.44, 0.32, 0.34), Color(0.52, 0.42, 0.28), 0.06, 3, 2)
			b.cone(Vector3(0, 0.52, 0), 0.12, 0.18, 0.18, 8, Color(0.46, 0.36, 0.24))
			b.cone(Vector3(0, 0.53, 0), 0.14, 0.14, 0.05, 8, ORANGE)
		"high_fence":
			_logs(b, -2.6, 9, 3.9)
			for y in [0.9, 2.8]:
				b.box(Vector3(0, y, -0.28), Vector3(5.8, 0.2, 0.14), DARK)
		"fence_gate":
			_logs(b, -1.75, 1, 4.1)
			_logs(b, 1.75, 1, 4.1)
			b.box(Vector3(0, 3.7, 0), Vector3(3.9, 0.35, 0.35), DARK)
		"gate_leaf":
			for i in 7:
				b.box(Vector3(0.22 + i * 0.43, 1.65, 0), Vector3(0.38, 3.1, 0.14), WOOD.darkened(0.07 * (i % 3)))
			for y in [0.7, 2.6]:
				b.box(Vector3(1.5, y, 0.10), Vector3(2.9, 0.2, 0.08), DARK)
			b.box(Vector3(1.5, 1.65, 0.10), Vector3(0.18, 2.3, 0.07), DARK, Basis(Vector3.BACK, 0.95))
