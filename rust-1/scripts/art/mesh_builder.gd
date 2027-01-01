class_name MeshBuilder
extends RefCounted
## Builds the game's own low-poly models in code: coloured triangles, flat
## normals for the light, and averaged normals (CUSTOM0) for the ink outline.

const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")

static var _materials: Dictionary = {}

var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


## The shared toon material. `outline` is the ink width in metres (0 = none).
static func material(outline := 0.02, glow := Color.BLACK, glow_energy := 0.0) -> ShaderMaterial:
	var key := "%.3f/%s/%.2f" % [outline, glow.to_html(), glow_energy]
	if not _materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = TOON
		mat.set_shader_parameter("glow", glow)
		mat.set_shader_parameter("glow_energy", glow_energy)
		if outline > 0.0:
			var ink := ShaderMaterial.new()
			ink.shader = OUTLINE
			ink.set_shader_parameter("width", outline)
			mat.next_pass = ink
		_materials[key] = mat
	return _materials[key]


## One triangle, turned so that it faces away from `inside`.
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, inside: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = n.normalized()
	if n.dot((a + b + c) / 3.0 - inside) < 0.0:
		n = -n
		var swap := b
		b = c
		c = swap
	# Godot draws clockwise triangles as front faces.
	for v in [a, c, b]:
		_verts.append(v)
		_normals.append(n)
		_colors.append(color)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, inside: Vector3) -> void:
	tri(a, b, c, color, inside)
	tri(a, c, d, color, inside)


## A box; `taper` scales its top.
func box(center: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY, taper := 1.0) -> MeshBuilder:
	var h := size * 0.5
	var p: Array[Vector3] = []
	for y in [-1.0, 1.0]:
		var s := taper if y > 0.0 else 1.0
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append(center + basis * Vector3(corner.x * h.x * s, y * h.y, corner.y * h.z * s))
	quad(p[0], p[1], p[2], p[3], color, center)
	quad(p[4], p[5], p[6], p[7], color, center)
	for i in 4:
		var j := (i + 1) % 4
		quad(p[i], p[j], p[j + 4], p[i + 4], color, center)
	return self


## A cylinder or cone standing on `base`. `jag` pulls every second corner in,
## which gives the ragged skirts of a pine.
func cone(base: Vector3, bottom: float, top: float, height: float, sides: int, color: Color,
		basis := Basis.IDENTITY, jag := 0.0, twist := 0.0) -> MeshBuilder:
	var lower: Array[Vector3] = []
	var upper: Array[Vector3] = []
	for i in sides:
		var a := TAU * i / sides + twist
		var dir := Vector3(cos(a), 0, sin(a))
		var pull := 1.0 - (jag if i % 2 == 1 else 0.0)
		var drop := Vector3(0, jag * bottom * 0.35 if i % 2 == 1 else 0.0, 0)
		lower.append(base + basis * (dir * bottom * pull + drop))
		upper.append(base + basis * (dir * top + Vector3(0, height, 0)))
	var mid := base + basis * Vector3(0, height * 0.4, 0)
	var foot := base + basis * Vector3(0, height * 0.08 * signf(jag), 0)
	var head := base + basis * Vector3(0, height, 0)
	for i in sides:
		var j := (i + 1) % sides
		quad(lower[i], lower[j], upper[j], upper[i], color, mid)
		tri(lower[i], lower[j], foot, color.darkened(0.25), mid)
		if top > 0.0:
			tri(upper[i], upper[j], head, color, mid)
	return self


## A round bar from one point to another: a leg, a branch, a pole.
func limb(from: Vector3, to: Vector3, start: float, end: float, color: Color, sides := 7) -> MeshBuilder:
	var along := to - from
	var up := along.normalized()
	var turn := Quaternion(Vector3.UP, up) if up.y > -0.999 else Quaternion(Vector3.RIGHT, PI)
	return cone(from, start, end, along.length(), sides, color, Basis(turn))


## A rounded lump (stone, leaves, muscle): a sphere stretched to `radii` and
## roughened by `rough`.
func blob(center: Vector3, radii: Vector3, color: Color, rough := 0.0, seed_value := 0,
		detail := 1, basis := Basis.IDENTITY) -> MeshBuilder:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	var moved: Dictionary = {}
	for face in _icosphere(detail):
		var out: Array[Vector3] = []
		for v: Vector3 in face:
			var key := v.snapped(Vector3.ONE * 0.001)
			if not moved.has(key):
				moved[key] = v * (1.0 + rng.randf_range(-rough, rough))
			out.append(center + basis * (moved[key] * radii))
		tri(out[0], out[1], out[2], color, center)
	return self


static func _icosphere(detail: int) -> Array:
	var g := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [
		Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0),
		Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g),
		Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
	var faces: Array = []
	for f in [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],
			[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]:
		faces.append([v[f[0]].normalized(), v[f[1]].normalized(), v[f[2]].normalized()])
	for i in detail:
		var finer: Array = []
		for f in faces:
			var ab: Vector3 = ((f[0] + f[1]) * 0.5).normalized()
			var bc: Vector3 = ((f[1] + f[2]) * 0.5).normalized()
			var ca: Vector3 = ((f[2] + f[0]) * 0.5).normalized()
			finer.append_array([[f[0], ab, ca], [f[1], bc, ab], [f[2], ca, bc], [ab, bc, ca]])
		faces = finer
	return faces


## Finishes the mesh. `smooth` lights it with the averaged normals (skin).
func build(smooth := false) -> ArrayMesh:
	var sums: Dictionary = {}
	for i in _verts.size():
		var key := _verts[i].snapped(Vector3.ONE * 0.002)
		sums[key] = sums.get(key, Vector3.ZERO) + _normals[i]
	var custom := PackedFloat32Array()
	var averaged := PackedVector3Array()
	for v in _verts:
		var n: Vector3 = sums[v.snapped(Vector3.ONE * 0.002)]
		n = n.normalized() if n.length_squared() > 1e-8 else Vector3.UP
		averaged.append(n)
		custom.append_array([n.x, n.y, n.z])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = averaged if smooth else _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
			Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


## Shortcut: the finished mesh as a node with the shared material.
func node(outline := 0.02, smooth := false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = build(smooth)
	instance.material_override = material(outline)
	return instance
