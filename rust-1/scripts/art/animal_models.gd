class_name AnimalModels
extends RefCounted
## Deer, boar, wolf and bear: a body and four legs that can swing. They look
## towards -z, like everything in Godot.

const INK := Color(0.06, 0.05, 0.05)
const LOOKS := {
	"wolf": {"fur": Color(0.45, 0.46, 0.50), "high": 0.78, "long": 0.42, "wide": 0.19, "leg": 0.060},
	"bear": {"fur": Color(0.36, 0.24, 0.16), "high": 1.05, "long": 0.62, "wide": 0.42, "leg": 0.15},
	"deer": {"fur": Color(0.62, 0.42, 0.25), "high": 1.10, "long": 0.48, "wide": 0.20, "leg": 0.045},
	"boar": {"fur": Color(0.33, 0.26, 0.23), "high": 0.58, "long": 0.40, "wide": 0.25, "leg": 0.060},
}

static var _cache: Dictionary = {}


## { root, legs: [4 nodes] }
static func make(kind: String) -> Dictionary:
	if not _cache.has(kind):
		_cache[kind] = [_body(kind), _leg(kind)]
	var look: Dictionary = LOOKS[kind]
	var root := Node3D.new()
	root.add_child(_show(_cache[kind][0]))
	var legs := []
	for z in [-1.0, 1.0]:
		for x in [-1.0, 1.0]:
			var leg := _show(_cache[kind][1])
			leg.position = Vector3(x * look["wide"] * 0.72, look["high"], z * look["long"] * 0.95)
			root.add_child(leg)
			legs.append(leg)
	return {"root": root, "legs": legs}


static func _show(mesh: Mesh) -> MeshInstance3D:
	return GameModels.show(mesh, 0.018)


static func _leg(kind: String) -> ArrayMesh:
	var look: Dictionary = LOOKS[kind]
	var r: float = look["leg"]
	var h: float = look["high"]
	var fur: Color = look["fur"]
	var b := MeshBuilder.new()
	b.cone(Vector3(0, 0.05 - h, 0), r * 0.75, r * 1.45, h * 0.95, 8, fur.darkened(0.12))
	b.blob(Vector3(0, 0.05 - h, -r * 0.6), Vector3(r * 1.15, 0.055, r * 1.7), fur.darkened(0.35), 0.0, 0, 1)
	return b.build(true)


static func _body(kind: String) -> ArrayMesh:
	var look: Dictionary = LOOKS[kind]
	var c: Color = look["fur"]
	var h: float = look["high"]
	var l: float = look["long"]
	var w: float = look["wide"]
	var dark := c.darkened(0.35)
	var pale := c.lightened(0.28)
	var b := MeshBuilder.new()
	b.blob(Vector3(0, h, -l * 0.65), Vector3(w * 1.1, w * 1.35, l * 0.75), c, 0.05, 1, 2)
	b.blob(Vector3(0, h * 0.98, l * 0.55), Vector3(w, w * 1.15, l * 0.78), c.darkened(0.06), 0.05, 2, 2)
	b.blob(Vector3(0, h - w * 0.55, 0), Vector3(w * 0.8, w * 0.7, l), pale, 0.03, 3, 2)
	if kind != "deer":
		b.blob(Vector3(0, h + w * 0.85, -l * 0.6), Vector3(w * 0.75, w * 0.62, l * 0.75), dark, 0.16, 4, 2)
	var head := Vector3(0, h + 0.20, -l * 1.75)
	match kind:
		"wolf":
			b.cone(Vector3(0, h + 0.02, -l), 0.19, 0.13, 0.36, 9, c, Basis(Vector3.RIGHT, -0.95))
			b.blob(head, Vector3(0.13, 0.125, 0.16), c, 0.03, 5, 2)
			b.box(head + Vector3(0, -0.035, -0.20), Vector3(0.10, 0.09, 0.20), pale)
			b.box(head + Vector3(0, 0, -0.30), Vector3(0.05, 0.04, 0.03), INK)
			for x in [-0.075, 0.075]:
				b.cone(head + Vector3(x, 0.08, 0.03), 0.048, 0.0, 0.15, 5, dark)
				b.box(head + Vector3(x * 0.85, 0.045, -0.135), Vector3(0.03, 0.025, 0.03), Color(0.95, 0.72, 0.20))
			b.cone(Vector3(0, h + 0.05, l * 1.15), 0.045, 0.10, 0.48, 7, dark, Basis(Vector3.RIGHT, 2.25))
		"bear":
			head = Vector3(0, h + 0.22, -l * 1.75)
			b.cone(Vector3(0, h + 0.05, -l * 0.9), 0.36, 0.24, 0.50, 10, c, Basis(Vector3.RIGHT, -1.1))
			b.blob(head, Vector3(0.24, 0.22, 0.24), c, 0.03, 5, 2)
			b.box(head + Vector3(0, -0.06, -0.27), Vector3(0.18, 0.15, 0.20), pale)
			b.box(head + Vector3(0, 0, -0.375), Vector3(0.09, 0.06, 0.03), INK)
			for x in [-0.17, 0.17]:
				b.blob(head + Vector3(x, 0.18, 0.04), Vector3(0.075, 0.075, 0.04), dark, 0.0, 0, 1)
				b.box(head + Vector3(x * 0.6, 0.05, -0.215), Vector3(0.035, 0.035, 0.03), INK)
		"deer":
			head = Vector3(0, h + 0.58, -l * 1.65)
			b.cone(Vector3(0, h + 0.05, -l * 0.95), 0.15, 0.085, 0.66, 9, c, Basis(Vector3.RIGHT, -0.52))
			b.blob(head, Vector3(0.095, 0.10, 0.14), c, 0.0, 5, 2)
			b.box(head + Vector3(0, -0.03, -0.17), Vector3(0.08, 0.08, 0.17), pale)
			b.box(head + Vector3(0, 0, -0.26), Vector3(0.05, 0.035, 0.03), INK)
			var horn := Color(0.86, 0.78, 0.62)
			for x in [-1.0, 1.0]:
				b.blob(head + Vector3(x * 0.13, 0.06, 0.05), Vector3(0.09, 0.04, 0.03), c, 0.0, 0, 1)
				b.box(head + Vector3(x * 0.085, 0.03, -0.07), Vector3(0.02, 0.03, 0.03), INK)
				b.cone(head + Vector3(x * 0.05, 0.08, 0.02), 0.022, 0.016, 0.42, 5, horn, Basis(Vector3.BACK, -x * 0.5))
				for i in 3:
					b.cone(head + Vector3(x * (0.10 + 0.07 * i), 0.20 + 0.12 * i, 0.02), 0.015, 0.0, 0.20, 5, horn,
							Basis(Vector3.RIGHT, -0.6) * Basis(Vector3.BACK, -x * 0.15))
			b.blob(Vector3(0, h + 0.06, l * 1.25), Vector3(0.05, 0.09, 0.05), Color(0.95, 0.93, 0.88), 0.0, 0, 1)
		"boar":
			head = Vector3(0, h + 0.02, -l * 1.75)
			var flat := Basis(Vector3.RIGHT, -PI * 0.5)
			b.blob(head + Vector3(0, 0, 0.08), Vector3(0.19, 0.20, 0.25), c, 0.04, 5, 2)
			b.cone(head + Vector3(0, -0.04, -0.12), 0.11, 0.075, 0.20, 9, pale, flat)
			b.cone(head + Vector3(0, -0.04, -0.32), 0.078, 0.078, 0.02, 9, Color(0.72, 0.50, 0.46), flat)
			for x in [-1.0, 1.0]:
				b.cone(head + Vector3(x * 0.10, 0.14, 0.05), 0.05, 0.0, 0.13, 5, dark)
				b.cone(head + Vector3(x * 0.10, -0.08, -0.22), 0.022, 0.0, 0.13, 5, Color(0.95, 0.92, 0.82), Basis(Vector3.BACK, -x * 0.5))
				b.box(head + Vector3(x * 0.14, 0.05, -0.08), Vector3(0.025, 0.025, 0.03), INK)
	return b.build(true)
