class_name GameModels
extends RefCounted
## The game's own models: trees, stones, houses, tools. Everything is built in
## code with MeshBuilder, so there are no files to license or import.

const BARK := Color(0.42, 0.29, 0.19)
const WOOD := Color(0.62, 0.42, 0.25)
const WOOD_DARK := Color(0.44, 0.29, 0.18)
const STONE := Color(0.56, 0.55, 0.59)
const ROOF := Color(0.80, 0.37, 0.20)
const SKIN := Color(0.80, 0.56, 0.40)
const STEEL := Color(0.62, 0.66, 0.72)

static var _cache: Dictionary = {}


static func _cached(key: String, make: Callable) -> ArrayMesh:
	if not _cache.has(key):
		_cache[key] = make.call()
	return _cache[key]


## A mesh as a node, with the toon material and an ink outline.
static func show(mesh: Mesh, outline := 0.03) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = MeshBuilder.material(outline)
	return node


# --- plants ---

static func pine(variant: int, snowy := false) -> ArrayMesh:
	return _cached("pine%d%s" % [variant, snowy], func() -> ArrayMesh:
		var b := MeshBuilder.new()
		var leaf := Color(0.16, 0.40, 0.26).lerp(Color(0.24, 0.47, 0.22), variant / 3.0)
		b.cone(Vector3(0, -0.4, 0), 0.30, 0.13, 2.4, 6, BARK)
		var layers := 4 + variant % 2
		var y := 1.3
		for i in layers:
			var k := float(i) / layers
			var width := lerpf(2.05, 0.75, k)
			var height := lerpf(2.1, 1.7, k)
			var color := leaf.lightened(k * 0.14)
			if snowy:
				color = color.lerp(Color(0.90, 0.95, 0.99), 0.25 + k * 0.65)
			b.cone(Vector3(0, y, 0), width, 0.0 if i == layers - 1 else 0.22, height, 12, color,
					Basis.IDENTITY, 0.24, i * 0.7 + variant)
			y += height * 0.52
		return b.build())


static func broadleaf(variant: int) -> ArrayMesh:
	return _cached("oak%d" % variant, func() -> ArrayMesh:
		var b := MeshBuilder.new()
		var leaf := Color(0.40, 0.58, 0.22).lerp(Color(0.55, 0.62, 0.20), variant / 3.0)
		b.cone(Vector3(0, -0.4, 0), 0.36, 0.20, 3.0, 7, BARK)
		b.cone(Vector3(0.05, 1.7, 0), 0.14, 0.07, 1.5, 5, BARK, Basis(Vector3.FORWARD, 0.7))
		b.blob(Vector3(0, 3.7, 0), Vector3(1.75, 1.35, 1.7), leaf, 0.10, variant)
		b.blob(Vector3(1.05, 3.1, 0.4), Vector3(1.05, 0.85, 1.0), leaf.darkened(0.10), 0.10, variant + 9)
		b.blob(Vector3(-1.0, 3.25, -0.5), Vector3(1.1, 0.9, 1.05), leaf.darkened(0.06), 0.10, variant + 5)
		b.blob(Vector3(0.1, 4.6, 0.1), Vector3(1.05, 0.8, 1.0), leaf.lightened(0.10), 0.10, variant + 3)
		return b.build())


static func dead_tree(variant: int) -> ArrayMesh:
	return _cached("dead%d" % variant, func() -> ArrayMesh:
		var b := MeshBuilder.new()
		var bark := Color(0.38, 0.33, 0.29)
		b.cone(Vector3(0, -0.4, 0), 0.32, 0.12, 4.2, 6, bark, Basis(Vector3.FORWARD, 0.06))
		for i in 5:
			var turn := Basis(Vector3.UP, i * 2.1 + variant) * Basis(Vector3.FORWARD, 0.95)
			b.cone(Vector3(0, 1.7 + i * 0.45, 0), 0.10, 0.02, 1.7 - i * 0.2, 5, bark.lightened(0.05), turn)
		return b.build())


## A tuft of grass. The tips are lighter than the roots.
static func tuft(color: Color) -> ArrayMesh:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	for i in 5:
		var a := i * 1.3
		var side := Vector3(cos(a), 0, sin(a)) * 0.05
		var lean := Vector3(sin(a * 2.0), 0, cos(a * 3.0)) * 0.13
		var root := Vector3(cos(a * 2.3), 0, sin(a * 1.7)) * 0.13
		verts.append_array([root - side, root + side, root + lean + Vector3(0, 0.30 + 0.05 * (i % 3), 0)])
		colors.append_array([color.darkened(0.18), color.darkened(0.18), color.lightened(0.18)])
		normals.append_array([Vector3.UP, Vector3.UP, Vector3.UP])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# --- stones and containers ---

static func rock(variant: int, ore := Color.TRANSPARENT) -> ArrayMesh:
	return _cached("rock%d%s" % [variant, ore.to_html()], func() -> ArrayMesh:
		var b := MeshBuilder.new()
		b.blob(Vector3(0, 0.45, 0), Vector3(1.05, 0.85, 0.95), STONE, 0.17, variant * 7)
		b.blob(Vector3(0.75, 0.2, 0.4), Vector3(0.55, 0.45, 0.5), STONE.darkened(0.10), 0.16, variant * 7 + 2, 0)
		if ore.a > 0.0:
			for i in 7:
				var turn := Basis(Vector3.UP, i * 0.95) * Basis(Vector3.RIGHT, 0.45 + 0.4 * (i % 3))
				b.blob(Vector3(0, 0.45, 0) + turn * Vector3(0, 0.90, 0), Vector3(0.22, 0.16, 0.20), ore, 0.2, i, 0)
		return b.build())


static func barrel(color: Color) -> ArrayMesh:
	return _cached("barrel" + color.to_html(), func() -> ArrayMesh:
		var b := MeshBuilder.new()
		b.cone(Vector3.ZERO, 0.36, 0.36, 1.05, 12, color)
		for y in [0.02, 0.35, 0.68, 0.98]:
			b.cone(Vector3(0, y, 0), 0.39, 0.39, 0.06, 12, color.darkened(0.28))
		b.box(Vector3(0, 0.55, 0.355), Vector3(0.30, 0.20, 0.03), Color(0.92, 0.80, 0.30))
		return b.build())


static func crystal() -> ArrayMesh:
	return _cached("crystal", func() -> ArrayMesh:
		var b := MeshBuilder.new()
		for i in 7:
			var turn := Basis(Vector3.UP, i * 0.9) * Basis(Vector3.RIGHT, 0.15 + 0.13 * i)
			var long := 2.3 - i * 0.22
			var color := Color(0.66, 0.36, 0.95).lerp(Color(0.86, 0.56, 1.0), (i % 3) / 2.0)
			b.cone(Vector3(0, -0.1, 0), 0.20, 0.27, long * 0.7, 6, color, turn)
			b.cone(turn * Vector3(0, long * 0.7 - 0.1, 0), 0.27, 0.0, long * 0.3, 6, color.lightened(0.2), turn)
		return b.build())


static func crater_stones() -> ArrayMesh:
	return _cached("crater", func() -> ArrayMesh:
		var b := MeshBuilder.new()
		for i in 9:
			var a := TAU * i / 9.0
			b.blob(Vector3(cos(a) * 1.7, 0.08, sin(a) * 1.7), Vector3(0.5, 0.35, 0.42),
					Color(0.27, 0.24, 0.31), 0.2, i, 0)
		return b.build())


# --- tools and the survivor ---

static func hatchet() -> ArrayMesh:
	return _cached("hatchet", func() -> ArrayMesh:
		var b := MeshBuilder.new()
		b.cone(Vector3(0, -0.28, 0), 0.026, 0.022, 0.70, 6, WOOD)
		b.box(Vector3(0, 0.31, -0.10), Vector3(0.055, 0.13, 0.20), STONE.lightened(0.08))
		b.box(Vector3(0, 0.31, -0.225), Vector3(0.022, 0.21, 0.07), STONE.lightened(0.28))
		b.box(Vector3(0, 0.31, 0.04), Vector3(0.05, 0.10, 0.07), STONE)
		for y in [0.23, 0.27, 0.35, 0.39]:
			b.box(Vector3(0, y, 0), Vector3(0.066, 0.022, 0.066), Color(0.80, 0.68, 0.45))
		return b.build())


static func forearm() -> ArrayMesh:
	return _cached("forearm", func() -> ArrayMesh:
		var b := MeshBuilder.new()
		b.blob(Vector3(0, -0.02, 0.30), Vector3(0.062, 0.066, 0.30), SKIN, 0.0, 0, 2)
		b.blob(Vector3(0, 0, 0), Vector3(0.060, 0.070, 0.066), SKIN.lightened(0.04), 0.0, 0, 2)
		for i in 4:
			b.blob(Vector3(-0.045, 0.045 - i * 0.030, -0.030), Vector3(0.034, 0.018, 0.030), SKIN.lightened(0.07), 0.0, 0, 1)
		b.cone(Vector3(0, -0.01, 0.16), 0.074, 0.070, 0.08, 10, Color(0.47, 0.30, 0.18), Basis(Vector3.RIGHT, PI * 0.5))
		return b.build(true))


# --- buildings ---

## A wall of stacked planks from `from` to `to` (on the ground plane).
static func _planks(b: MeshBuilder, from: Vector3, to: Vector3, low: float, high: float, color: Color,
		thick := 0.16, board := 0.32) -> void:
	var along := to - from
	var turn := Basis(Vector3.UP, atan2(-along.z, along.x))
	var rows := maxi(1, roundi((high - low) / board))
	var h := (high - low) / rows
	for i in rows:
		var shade := color.darkened(0.07 * (i * 5 % 3)).lightened(0.04 * (i % 2))
		b.box(Vector3((from.x + to.x) * 0.5, low + h * (i + 0.5), (from.z + to.z) * 0.5),
				Vector3(along.length(), h * 0.94, thick + 0.03 * (i % 2)), shade, turn)


## A wooden house with a stone foot, an open door and a tiled gable roof.
static func cabin() -> ArrayMesh:
	return _cached("cabin", func() -> ArrayMesh:
		var b := MeshBuilder.new()
		var w := 3.2
		var d := 2.6
		var top := 2.9
		b.box(Vector3(0, -0.35, 0), Vector3(w * 2 + 0.5, 1.1, d * 2 + 0.5), STONE.darkened(0.05))
		b.box(Vector3(0, 0.22, 0), Vector3(w * 2, 0.08, d * 2), WOOD_DARK)
		# A plank ramp instead of steps: the player walks, he does not climb.
		for i in 4:
			b.box(Vector3(0.45 + i * 0.30, 0.0, d + 0.95), Vector3(0.28, 0.10, 2.3),
					WOOD.darkened(0.08 * (i % 2)), Basis(Vector3.RIGHT, 0.21))
		var y0 := 0.25
		_planks(b, Vector3(-w, 0, -d), Vector3(w, 0, -d), y0, top, WOOD)
		_planks(b, Vector3(-w, 0, d), Vector3(0.3, 0, d), y0, top, WOOD)
		_planks(b, Vector3(1.5, 0, d), Vector3(w, 0, d), y0, top, WOOD)
		_planks(b, Vector3(0.3, 0, d), Vector3(1.5, 0, d), 2.35, top, WOOD)
		for x in [-w, w]:
			_planks(b, Vector3(x, 0, -d), Vector3(x, 0, -0.55), y0, top, WOOD)
			_planks(b, Vector3(x, 0, 0.55), Vector3(x, 0, d), y0, top, WOOD)
			_planks(b, Vector3(x, 0, -0.55), Vector3(x, 0, 0.55), y0, 1.2, WOOD)
			_planks(b, Vector3(x, 0, -0.55), Vector3(x, 0, 0.55), 2.1, top, WOOD)
			b.box(Vector3(x, 1.65, 0), Vector3(0.08, 0.9, 0.07), WOOD_DARK)
			b.box(Vector3(x, 1.65, 0), Vector3(0.08, 0.07, 1.1), WOOD_DARK)
			for z in [-d, d]:
				b.box(Vector3(x, 1.5, z), Vector3(0.30, 2.9, 0.30), WOOD_DARK)
		# The door stands open.
		var open := Basis(Vector3.UP, 1.9)
		b.box(Vector3(0.3, 1.3, d) + open * Vector3(0.58, 0, 0), Vector3(1.14, 2.05, 0.09), WOOD_DARK, open)
		# Gable ends and roof.
		var ridge := 4.5
		for x in [-w, w]:
			var steps := 5
			for i in steps:
				var k := (i + 0.5) / steps
				b.box(Vector3(x, lerpf(top, ridge, k), 0), Vector3(0.16, (ridge - top) / steps * 0.95, d * 2 * (1.0 - k)),
						WOOD.darkened(0.06 * (i % 2)))
		var pitch := atan2(ridge - top, d)
		for side in [-1.0, 1.0]:
			var turn := Basis(Vector3.RIGHT, side * pitch)
			var length := Vector2(ridge - top, d).length() + 0.55
			for i in 5:
				var k := (i + 0.5) / 5.0
				var along := lerpf(-0.05, length, k)
				var pos := Vector3(0, ridge + 0.12, 0) + Vector3(0, -sin(pitch), side * cos(pitch)) * along
				b.box(pos + Vector3(0, 0.05 * (i % 2), 0), Vector3(w * 2 + 0.9, 0.13, length / 5.0 + 0.10),
						ROOF.darkened(0.08 * (i % 2)), turn)
		b.box(Vector3(0, ridge + 0.20, 0), Vector3(w * 2 + 1.0, 0.18, 0.34), ROOF.darkened(0.22))
		b.box(Vector3(-1.8, 4.6, -1.0), Vector3(0.7, 1.9, 0.7), STONE.darkened(0.12))
		return b.build())


## An abandoned petrol station: canopy, pumps and a small shop.
static func petrol_station() -> ArrayMesh:
	return _cached("station", func() -> ArrayMesh:
		var b := MeshBuilder.new()
		var red := Color(0.80, 0.25, 0.20)
		var white := Color(0.90, 0.88, 0.82)
		var concrete := Color(0.62, 0.61, 0.60)
		b.box(Vector3(0, -0.17, 0), Vector3(20, 0.5, 14), concrete)
		# Canopy.
		for x in [-3.6, 3.6]:
			for z in [1.2, 5.2]:
				b.box(Vector3(x, 2.4, z), Vector3(0.35, 4.6, 0.35), white)
		b.box(Vector3(0, 4.85, 3.2), Vector3(9.6, 0.45, 6.4), white)
		b.box(Vector3(0, 4.85, 3.2), Vector3(9.8, 0.20, 6.6), red)
		# Pumps.
		for x in [-1.8, 1.8]:
			b.box(Vector3(x, 0.20, 3.2), Vector3(1.6, 0.22, 1.1), concrete.lightened(0.15))
			b.box(Vector3(x, 1.10, 3.2), Vector3(0.75, 1.6, 0.55), red)
			b.box(Vector3(x, 1.55, 3.2), Vector3(0.55, 0.40, 0.60), Color(0.16, 0.20, 0.24))
			b.box(Vector3(x, 2.00, 3.2), Vector3(0.80, 0.18, 0.60), white)
			b.box(Vector3(x + 0.46, 1.1, 3.2), Vector3(0.10, 0.55, 0.14), Color(0.15, 0.15, 0.17))
		# Shop: walls around a doorway, with window gaps in front.
		var z0 := -6.0
		var z1 := -1.6
		var h := 3.3
		b.box(Vector3(0, h * 0.5, z0), Vector3(11, h, 0.25), white)
		for x in [-5.5, 5.5]:
			b.box(Vector3(x, h * 0.5, (z0 + z1) * 0.5), Vector3(0.25, h, z1 - z0), white.darkened(0.06))
		for part in [[-3.4, 4.2], [3.4, 4.2]]:
			b.box(Vector3(part[0], 0.5, z1), Vector3(part[1], 1.0, 0.25), white)
			b.box(Vector3(part[0], 2.9, z1), Vector3(part[1], 0.8, 0.25), white)
			for k in [-0.5, 0.0, 0.5]:
				b.box(Vector3(part[0] + k * part[1], 1.75, z1), Vector3(0.12, 1.5, 0.18), red.darkened(0.2))
		b.box(Vector3(0, 2.9, z1), Vector3(2.6, 0.8, 0.25), white)
		b.box(Vector3(0, h + 0.12, (z0 + z1) * 0.5), Vector3(11.6, 0.30, z1 - z0 + 0.7), red)
		# Shelves inside and a counter.
		for x in [-4.2, -2.6]:
			for y in [0.45, 1.0, 1.55]:
				b.box(Vector3(x, y, -4.0), Vector3(0.6, 0.08, 2.4), STEEL)
			b.box(Vector3(x, 0.9, -5.2), Vector3(0.6, 1.6, 0.08), STEEL.darkened(0.2))
		b.box(Vector3(3.4, 0.65, -4.2), Vector3(0.8, 1.1, 2.4), WOOD_DARK)
		# Road sign.
		b.box(Vector3(8.4, 2.9, 5.6), Vector3(0.30, 5.8, 0.30), STEEL.darkened(0.2))
		b.box(Vector3(8.4, 6.0, 5.6), Vector3(2.4, 1.6, 0.30), red)
		b.box(Vector3(8.4, 6.0, 5.6), Vector3(1.7, 0.9, 0.36), white)
		return b.build())


## The 3 m building block for each tier.
static func building_block(tier: String) -> ArrayMesh:
	return _cached("block" + tier, func() -> ArrayMesh:
		var b := MeshBuilder.new()
		match tier:
			"Twig":
				var twig := Color(0.74, 0.60, 0.38)
				b.box(Vector3.ZERO, Vector3(2.7, 2.9, 2.7), twig.darkened(0.45))
				for side in 4:
					var turn := Basis(Vector3.UP, side * PI * 0.5)
					for i in 11:
						b.box(turn * Vector3(-1.4 + i * 0.28, 0, 1.42), Vector3(0.13, 2.96, 0.12),
								twig.darkened(0.08 * (i % 3)), turn * Basis(Vector3.BACK, 0.02 * (i % 3 - 1)))
					for y in [-0.95, 0.0, 0.95]:
						b.box(turn * Vector3(0, y, 1.50), Vector3(3.0, 0.11, 0.08), twig.darkened(0.25), turn)
			"Wood":
				b.box(Vector3.ZERO, Vector3(2.8, 2.98, 2.8), WOOD_DARK)
				for side in 4:
					var turn := Basis(Vector3.UP, side * PI * 0.5)
					for i in 8:
						b.box(turn * Vector3(0, -1.31 + i * 0.374, 1.42), Vector3(2.8, 0.345, 0.14),
								WOOD.darkened(0.07 * (i * 5 % 3)), turn)
					b.box(turn * Vector3(1.41, 0, 1.41), Vector3(0.22, 3.0, 0.22), WOOD_DARK, turn)
			"Stone":
				b.box(Vector3.ZERO, Vector3(2.8, 2.98, 2.8), STONE.darkened(0.45))
				for side in 4:
					var turn := Basis(Vector3.UP, side * PI * 0.5)
					for row in 6:
						for i in 4:
							var x := -1.12 + i * 0.75 - (0.0 if row % 2 == 0 else 0.18)
							b.box(turn * Vector3(clampf(x, -1.13, 1.13), -1.24 + row * 0.497, 1.42), Vector3(0.70, 0.455, 0.16),
									STONE.darkened(0.06 * ((row * 3 + i * 5) % 4)), turn, 0.96)
			_:
				var plate := STEEL if tier == "Sheet Metal" else Color(0.33, 0.37, 0.42)
				b.box(Vector3.ZERO, Vector3(2.8, 2.98, 2.8), plate.darkened(0.35))
				for side in 4:
					var turn := Basis(Vector3.UP, side * PI * 0.5)
					if tier == "Sheet Metal":
						for i in 12:
							b.box(turn * Vector3(-1.32 + i * 0.24, 0, 1.42), Vector3(0.15, 2.9, 0.14),
									plate.darkened(0.10 * (i % 2)), turn)
					else:
						for x in [-0.73, 0.73]:
							for y in [-0.73, 0.73]:
								b.box(turn * Vector3(x, y, 1.42), Vector3(1.38, 1.38, 0.18), plate, turn, 0.97)
								for cx in [-0.55, 0.55]:
									for cy in [-0.55, 0.55]:
										b.box(turn * Vector3(x + cx, y + cy, 1.53), Vector3(0.12, 0.12, 0.06), plate.lightened(0.35), turn)
					for y in [-1.42, 1.42]:
						b.box(turn * Vector3(0, y, 1.46), Vector3(3.0, 0.16, 0.16), plate.darkened(0.2), turn)
		return b.build())
