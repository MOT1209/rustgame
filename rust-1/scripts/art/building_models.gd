class_name BuildingModels
extends RefCounted
## The look and the collision boxes of the building pieces, for every tier.

const WOOD := Color(0.66, 0.45, 0.27)
const DARK := Color(0.44, 0.29, 0.18)
const STONE := Color(0.60, 0.59, 0.63)
const TWIG := Color(0.76, 0.62, 0.40)
const TIN := Color(0.62, 0.66, 0.72)
const PLATE := Color(0.36, 0.40, 0.46)
const ROOF := Color(0.80, 0.37, 0.20)
const GOLD := Color(0.86, 0.72, 0.30)

## Openings: the solid parts of each wall kind as [x0, x1, y0, y1].
const WALL_PARTS := {
	"wall": [[-1.4, 1.4, 0.0, 2.8]],
	"door": [[-1.4, -0.6, 0.0, 2.8], [0.6, 1.4, 0.0, 2.8], [-0.6, 0.6, 2.15, 2.8]],
	"half": [[-1.5, 1.5, 0.0, 1.35]],
	"garage": [[-1.4, -1.25, 0.0, 2.8], [1.25, 1.4, 0.0, 2.8], [-1.25, 1.25, 2.5, 2.8]],
	"slant": [[-2.06, 2.06, 0.0, 2.8]],
	"bars": [[-1.4, 1.4, 0.0, 1.05], [-1.4, 1.4, 2.05, 2.8], [-1.4, -0.6, 1.05, 2.05], [0.6, 1.4, 1.05, 2.05]],
	"window": [[-1.4, 1.4, 0.0, 1.05], [-1.4, 1.4, 2.05, 2.8], [-1.4, -0.6, 1.05, 2.05], [0.6, 1.4, 1.05, 2.05]],
}
const ROOF_RISE := 1.9
## The corner touches the edges +z and +x; the slant closes its long side.
const TRIANGLE := [Vector3(-1.5, 0, 1.5), Vector3(1.5, 0, 1.5), Vector3(1.5, 0, -1.5)]

static var _cache: Dictionary = {}


static func mesh(piece: String, tier: String) -> ArrayMesh:
	var key := piece + tier
	if not _cache.has(key):
		var b := MeshBuilder.new()
		match piece:
			"foundation":
				_slab(b, tier, 0.16)
				b.box(Vector3(0, -1.38, 0), Vector3(2.98, 2.44, 2.98), DARK if tier in ["Twig", "Wood"] else _base(tier).darkened(0.12))
			"floor":
				_slab(b, tier, 0.20)
			"corner":
				_prism(b, _base(tier), 2.6)
			"corner_floor":
				_prism(b, _base(tier), 0.20)
			"half":
				_fill(b, WALL_PARTS["half"][0], tier)
				b.box(Vector3(0, 1.38, 0), Vector3(3.0, 0.10, 0.32), _base(tier).darkened(0.25))
			"stairs":
				_stairs(b, tier)
			"roof":
				_roof(b, tier)
			"cupboard":
				_cupboard(b)
			_:
				_wall(b, piece, tier)
		_cache[key] = b.build()
	return _cache[key]


## Collision boxes as [center, size, tilt around x].
static func shapes(piece: String) -> Array:
	match piece:
		"foundation":
			return [[Vector3(0, -1.3, 0), Vector3(3.0, 2.6, 3.0), 0.0]]
		"floor":
			return [[Vector3(0, -0.10, 0), Vector3(3.0, 0.20, 3.0), 0.0]]
		"stairs":
			return [[Vector3(0, 1.42, 0.08), Vector3(1.6, 0.14, 4.24), PI * 0.25]]
		"roof":
			return [[Vector3(0, ROOF_RISE * 0.5 + 0.05, 0), Vector3(3.0, 0.16, 3.6), atan2(ROOF_RISE, 3.0)]]
		"cupboard":
			return [[Vector3(0, 0.95, -0.9), Vector3(1.1, 1.9, 0.7), 0.0]]
	if piece == "half":
		return [[Vector3(0, 0.71, 0), Vector3(3.0, 1.43, 0.26), 0.0]]
	var wide := 4.24 if piece == "slant" else 3.0
	var out := [[Vector3(0, 2.9, 0), Vector3(wide, 0.2, 0.28), 0.0]]
	if piece == "bars":
		out.append([Vector3(0, 1.55, 0), Vector3(1.2, 1.0, 0.08), 0.0])
	for r in WALL_PARTS[piece]:
		out.append([Vector3((r[0] + r[1]) * 0.5, (r[2] + r[3]) * 0.5, 0), Vector3(r[1] - r[0] + 0.2 * float(r[1] - r[0] > 0.7), r[3] - r[2], 0.24), 0.0])
	return out


static func _base(tier: String) -> Color:
	return {"Twig": TWIG, "Wood": WOOD, "Stone": STONE, "SheetMetal": TIN}.get(tier, PLATE)


## Fills a wall area with the pattern of the tier.
static func _fill(b: MeshBuilder, r: Array, tier: String) -> void:
	var w: float = r[1] - r[0]
	var h: float = r[3] - r[2]
	var mid := Vector3((r[0] + r[1]) * 0.5, (r[2] + r[3]) * 0.5, 0)
	match tier:
		"Twig":
			var n := maxi(1, roundi(w / 0.21))
			for i in n:
				b.box(Vector3(r[0] + w * (i + 0.5) / n, mid.y, 0), Vector3(0.10, h, 0.10),
						TWIG.darkened(0.08 * (i % 3)), Basis(Vector3.BACK, 0.02 * (i % 3 - 1)))
			for y in [r[2] + 0.2, r[3] - 0.2]:
				for z in [-0.07, 0.07]:
					b.box(Vector3(mid.x, y, z), Vector3(w, 0.09, 0.07), TWIG.darkened(0.25))
		"Wood":
			var rows := maxi(1, roundi(h / 0.35))
			for i in rows:
				b.box(Vector3(mid.x, r[2] + h * (i + 0.5) / rows, 0), Vector3(w, h / rows * 0.94, 0.20 + 0.03 * (i % 2)),
						WOOD.darkened(0.07 * (i * 5 % 3)))
		"Stone":
			b.box(mid, Vector3(w * 0.98, h * 0.98, 0.14), STONE.darkened(0.45))
			var rows := maxi(1, roundi(h / 0.47))
			for i in rows:
				var n := maxi(1, roundi(w / 0.75))
				var cuts := [r[0]]
				for k in range(1, n + 1):
					var c: float = r[0] + w * (k - (0.5 if i % 2 == 1 else 0.0)) / n
					if c > r[0] + 0.05 and c < r[1] - 0.05:
						cuts.append(c)
				cuts.append(r[1])
				for k in cuts.size() - 1:
					b.box(Vector3((cuts[k] + cuts[k + 1]) * 0.5, r[2] + h * (i + 0.5) / rows, 0),
							Vector3(cuts[k + 1] - cuts[k] - 0.04, h / rows - 0.04, 0.26), STONE.darkened(0.06 * ((i * 3 + k * 5) % 4)))
		"SheetMetal":
			b.box(mid, Vector3(w, h, 0.12), TIN.darkened(0.25))
			var n := maxi(2, roundi(w / 0.22))
			for i in n:
				b.box(Vector3(r[0] + w * (i + 0.5) / n, mid.y, 0), Vector3(w / n * 0.62, h * 0.98, 0.22), TIN.darkened(0.08 * (i % 2)))
		_:
			b.box(mid, Vector3(w * 0.98, h * 0.98, 0.24), PLATE)
			for x in [r[0] + 0.12, r[1] - 0.12]:
				for y in [r[2] + 0.12, mid.y, r[3] - 0.12]:
					b.box(Vector3(x, y, 0), Vector3(0.09, 0.09, 0.32), PLATE.lightened(0.35))


static func _wall(b: MeshBuilder, kind: String, tier: String) -> void:
	for r in WALL_PARTS[kind]:
		_fill(b, r, tier)
	var frame: Color = DARK if tier == "Wood" else _base(tier).darkened(0.18)
	var end := 2.06 if kind == "slant" else 1.44
	for x in [-end, end]:
		b.box(Vector3(x, 1.5, 0), Vector3(0.17, 3.0, 0.30), frame)
	b.box(Vector3(0, 2.90, 0), Vector3(end * 2.0 - 0.08, 0.20, 0.28), frame)
	if kind == "bars":
		for i in 5:
			b.cone(Vector3(-0.48 + i * 0.24, 1.05, 0), 0.028, 0.028, 1.0, 6, TIN.darkened(0.3))
		b.box(Vector3(0, 1.55, 0), Vector3(1.2, 0.05, 0.06), TIN.darkened(0.3))
	if kind == "window":
		b.box(Vector3(0, 1.55, 0), Vector3(0.07, 1.0, 0.08), frame)
		b.box(Vector3(0, 1.55, 0), Vector3(1.2, 0.07, 0.08), frame)


static func _slab(b: MeshBuilder, tier: String, thick: float) -> void:
	for i in 8:
		b.box(Vector3(-1.31 + i * 0.375, -thick * 0.5, 0), Vector3(0.35, thick, 2.98), _base(tier).darkened(0.06 * (i * 5 % 3)))


## Half a slab, cut from corner to corner.
static func _prism(b: MeshBuilder, color: Color, thick: float) -> void:
	var down := Vector3(0, -thick, 0)
	var inside := Vector3(0.5, -thick * 0.5, 0.5)
	b.tri(TRIANGLE[0], TRIANGLE[1], TRIANGLE[2], color, inside)
	b.tri(TRIANGLE[0] + down, TRIANGLE[1] + down, TRIANGLE[2] + down, color, inside)
	for i in 3:
		var p: Vector3 = TRIANGLE[i]
		var q: Vector3 = TRIANGLE[(i + 1) % 3]
		b.quad(p, q, q + down, p + down, color.darkened(0.14 + 0.05 * i), inside)


static func garage_leaf() -> ArrayMesh:
	if not _cache.has("garage_leaf"):
		var b := MeshBuilder.new()
		for i in 7:
			b.box(Vector3(0, 0.19 + i * 0.35, 0), Vector3(2.46, 0.33, 0.08 + 0.04 * (i % 2)), TIN.darkened(0.08 * (i % 2)))
		b.box(Vector3(0, 0.55, -0.09), Vector3(0.3, 0.1, 0.08), Color(0.78, 0.36, 0.18))
		b.box(Vector3(0, 0.55, 0.09), Vector3(0.3, 0.1, 0.08), Color(0.78, 0.36, 0.18))
		_cache["garage_leaf"] = b.build()
	return _cache["garage_leaf"]


static func _stairs(b: MeshBuilder, tier: String) -> void:
	for i in 9:
		b.box(Vector3(0, 0.333 * (i + 1) - 0.06, 1.34 - i * 0.333), Vector3(1.5, 0.12, 0.40), _base(tier).darkened(0.07 * (i % 2)))
	for x in [-0.8, 0.8]:
		b.box(Vector3(x, 1.36, 0.05), Vector3(0.10, 0.26, 4.1), _base(tier).darkened(0.3), Basis(Vector3.RIGHT, PI * 0.25))


## A slope over one cell: low at +z, high at -z, with closed sides.
static func _roof(b: MeshBuilder, tier: String) -> void:
	var color := ROOF if tier in ["Twig", "Wood", "Stone"] else _base(tier)
	var turn := Basis(Vector3.RIGHT, atan2(ROOF_RISE, 3.0))
	for i in 6:
		var k := (i + 0.5) / 6.0 * 1.12 - 0.12
		b.box(Vector3(0, ROOF_RISE * k + 0.10 + 0.05 * (i % 2), 1.5 - 3.0 * k), Vector3(3.1, 0.12, 0.74), color.darkened(0.09 * (i % 2)), turn)
	for x in [-1.42, 1.42]:
		for i in 5:
			var k := (i + 0.5) / 5.0
			b.box(Vector3(x, ROOF_RISE * k * 0.98, -1.5 + 1.5 * (1.0 - k)), Vector3(0.14, ROOF_RISE / 5.0 * 0.95, 3.0 * (1.0 - k)),
					_base(tier).darkened(0.06 * (i % 2)))


static func _cupboard(b: MeshBuilder) -> void:
	var z := -0.9
	b.box(Vector3(0, 0.95, z), Vector3(1.1, 1.9, 0.6), DARK)
	for x in [-0.27, 0.27]:
		b.box(Vector3(x, 0.95, z + 0.31), Vector3(0.50, 1.75, 0.06), WOOD)
		b.box(Vector3(x * 0.35, 0.95, z + 0.36), Vector3(0.05, 0.22, 0.05), GOLD)


## The door leaf; its hinge is at x = 0.
static func door_leaf() -> ArrayMesh:
	if not _cache.has("leaf"):
		var b := MeshBuilder.new()
		for i in 4:
			b.box(Vector3(0.15 + i * 0.29, 1.06, 0), Vector3(0.27, 2.08, 0.09), DARK.lightened(0.10 * (i % 2)))
		for y in [0.45, 1.65]:
			b.box(Vector3(0.58, y, 0.0), Vector3(1.14, 0.14, 0.15), DARK.darkened(0.2))
		b.box(Vector3(0.98, 1.05, 0.0), Vector3(0.14, 0.18, 0.24), GOLD)
		_cache["leaf"] = b.build()
	return _cache["leaf"]
