class_name Clothes
extends RefCounted
## Sews the garments onto the survivor's body (see survivor.gd for the parts).

const CLOTH := Color(0.70, 0.62, 0.47)
const HIDE := Color(0.46, 0.29, 0.18)
const FUR := Color(0.45, 0.46, 0.50)
const STEEL := Color(0.58, 0.62, 0.66)
const RUST := Color(0.78, 0.36, 0.18)
const YELLOW := Color(0.90, 0.74, 0.20)
const BLACK := Color(0.15, 0.16, 0.17)
## The sleeve and the glove, also seen in first person.
const SLEEVES := {"cloth_shirt": CLOTH, "hide_vest": HIDE, "hazmat": YELLOW}


static func sleeve(ids: Array) -> Color:
	for id in SLEEVES:
		if id in ids:
			return SLEEVES[id]
	return Color.TRANSPARENT


static func glove(ids: Array) -> Color:
	return BLACK if "hazmat" in ids else (HIDE.darkened(0.2) if "leather_gloves" in ids else Color.TRANSPARENT)


static func _jacket(torso: Node3D, arms: Array, c: Color) -> MeshBuilder:
	var t := MeshBuilder.new()
	t.blob(Vector3(0, 1.07, 0), Vector3(0.225, 0.24, 0.165), c, 0.0, 0, 2)
	t.blob(Vector3(0, 1.33, 0), Vector3(0.285, 0.25, 0.215), c, 0.0, 0, 2)
	t.cone(Vector3(0, 0.80, 0), 0.25, 0.215, 0.20, 12, c.darkened(0.08))
	for x in [-0.25, 0.25]:
		t.blob(Vector3(x, 1.45, 0), Vector3(0.125, 0.115, 0.125), c, 0.0, 0, 2)
	t.cone(Vector3(0, 1.50, 0), 0.115, 0.095, 0.07, 10, c.darkened(0.2))
	for arm in arms:
		var a := MeshBuilder.new()
		a.blob(Vector3(0, -0.14, 0), Vector3(0.086, 0.19, 0.090), c, 0.0, 0, 2)
		a.blob(Vector3(0, -0.40, -0.02), Vector3(0.069, 0.18, 0.072), c.darkened(0.06), 0.0, 0, 2)
		arm.add_child(a.node(0.012, true))
	return t


static func _trousers(legs: Array, c: Color) -> void:
	for leg in legs:
		var l := MeshBuilder.new()
		l.blob(Vector3(0, -0.20, 0), Vector3(0.112, 0.27, 0.118), c, 0.0, 0, 2)
		l.blob(Vector3(0, -0.56, 0.01), Vector3(0.086, 0.25, 0.092), c, 0.0, 0, 2)
		leg.add_child(l.node(0.012, true))


static func _boots(legs: Array, c: Color) -> void:
	for leg in legs:
		var l := MeshBuilder.new()
		l.blob(Vector3(0, -0.80, -0.05), Vector3(0.082, 0.075, 0.155), c, 0.0, 0, 2)
		l.cone(Vector3(0, -0.80, 0), 0.088, 0.096, 0.24, 10, c)
		leg.add_child(l.node(0.012, true))


static func _gloves(arms: Array, c: Color) -> void:
	for arm in arms:
		var a := MeshBuilder.new()
		a.blob(Vector3(0, -0.61, -0.04), Vector3(0.060, 0.070, 0.066), c, 0.0, 0, 2)
		a.cone(Vector3(0, -0.58, -0.03), 0.060, 0.070, 0.09, 9, c.darkened(0.1))
		arm.add_child(a.node(0.012, true))


static func put_on(torso: Node3D, legs: Array, arms: Array, ids: Array) -> void:
	if "hazmat" in ids:
		_suit(torso, legs, arms)
		return
	var belt := MeshBuilder.new()
	belt.cone(Vector3(0, 0.95, 0), 0.232, 0.232, 0.06, 12, Color(0.20, 0.15, 0.11))
	belt.box(Vector3(0, 0.98, -0.225), Vector3(0.08, 0.07, 0.03), Color(0.75, 0.68, 0.45))
	torso.add_child(belt.node(0.010))
	for id in ids:
		match id:
			"cloth_shirt":
				var t := _jacket(torso, arms, CLOTH)
				for i in 3:
					t.box(Vector3(-0.10 + 0.10 * i, 1.15 + 0.09 * i, -0.205), Vector3(0.10, 0.09, 0.05), CLOTH.lightened(0.12 * i - 0.1), Basis(Vector3.BACK, 0.3 * i))
				torso.add_child(t.node(0.012, true))
			"hide_vest":
				var t := _jacket(torso, arms, HIDE)
				for x in [-0.25, 0.25]:
					t.blob(Vector3(x, 1.52, 0), Vector3(0.14, 0.09, 0.14), Color(0.70, 0.60, 0.46), 0.18, 3, 2)
				for i in 4:
					t.box(Vector3(0, 1.09 + i * 0.11, -0.215), Vector3(0.16, 0.02, 0.03), Color(0.82, 0.72, 0.52))
				torso.add_child(t.node(0.012, true))
			"cloth_pants":
				_trousers(legs, CLOTH.darkened(0.25))
			"hide_pants":
				_trousers(legs, HIDE.darkened(0.15))
			"leather_boots":
				_boots(legs, Color(0.22, 0.17, 0.14))
			"leather_gloves":
				_gloves(arms, HIDE.darkened(0.2))
			"metal_plate":
				_plate(torso, legs, arms)
			"cloth_cap", "wolf_hood", "metal_mask", "bandana":
				torso.add_child(_hat(id).node(0.012))


static func _hat(id: String) -> MeshBuilder:
	var h := MeshBuilder.new()
	match id:
		"cloth_cap":
			h.blob(Vector3(0, 1.80, 0.02), Vector3(0.15, 0.12, 0.155), Color(0.60, 0.28, 0.20), 0.04, 1, 2)
			h.box(Vector3(0, 1.77, -0.01), Vector3(0.27, 0.05, 0.28), Color(0.45, 0.19, 0.14))
		"wolf_hood":
			h.blob(Vector3(0, 1.83, 0.03), Vector3(0.165, 0.13, 0.17), FUR, 0.08, 2, 2)
			h.blob(Vector3(0, 1.66, 0.09), Vector3(0.15, 0.16, 0.11), FUR.darkened(0.1), 0.08, 4, 2)
			for x in [-0.09, 0.09]:
				h.cone(Vector3(x, 1.92, 0), 0.045, 0.0, 0.12, 5, FUR.darkened(0.15))
		"bandana":
			h.blob(Vector3(0, 1.64, -0.035), Vector3(0.120, 0.085, 0.120), Color(0.24, 0.36, 0.50), 0.03, 2, 2)
		"metal_mask":
			h.blob(Vector3(0, 1.73, -0.02), Vector3(0.150, 0.180, 0.165), STEEL, 0.0, 0, 2)
			h.box(Vector3(0, 1.755, -0.170), Vector3(0.21, 0.035, 0.05), Color(0.05, 0.05, 0.06))
			h.box(Vector3(0, 1.64, -0.165), Vector3(0.05, 0.14, 0.05), STEEL.darkened(0.25))
	return h


static func _plate(torso: Node3D, legs: Array, arms: Array) -> void:
	var t := MeshBuilder.new()
	t.box(Vector3(0, 1.32, -0.225), Vector3(0.40, 0.36, 0.06), STEEL, Basis(Vector3.RIGHT, 0.08), 1.1)
	t.box(Vector3(0, 1.07, -0.20), Vector3(0.32, 0.13, 0.05), STEEL.darkened(0.15))
	t.box(Vector3(0, 1.28, 0.225), Vector3(0.40, 0.42, 0.06), STEEL.darkened(0.2))
	for x in [-0.14, 0.14]:
		for y in [1.20, 1.44]:
			t.box(Vector3(x, y, -0.265), Vector3(0.03, 0.03, 0.02), STEEL.lightened(0.4))
	for x in [-0.29, 0.29]:
		t.box(Vector3(x, 1.52, 0), Vector3(0.19, 0.09, 0.24), RUST, Basis(Vector3.BACK, -0.35 * signf(x)))
	torso.add_child(t.node(0.012))
	for leg in legs:
		var l := MeshBuilder.new()
		l.box(Vector3(0, -0.42, -0.10), Vector3(0.14, 0.13, 0.05), STEEL)
		l.box(Vector3(0, -0.20, -0.12), Vector3(0.16, 0.20, 0.04), RUST)
		leg.add_child(l.node(0.012))
	for arm in arms:
		var a := MeshBuilder.new()
		a.box(Vector3(0, -0.42, -0.05), Vector3(0.12, 0.20, 0.10), STEEL)
		arm.add_child(a.node(0.012))


static func _suit(torso: Node3D, legs: Array, arms: Array) -> void:
	var t := _jacket(torso, arms, YELLOW)
	t.cone(Vector3(0, 0.95, 0), 0.232, 0.232, 0.06, 12, BLACK)
	for x in [-0.13, 0.13]:
		t.cone(Vector3(x, 1.02, 0.26), 0.095, 0.095, 0.48, 10, Color(0.30, 0.42, 0.36))
	t.box(Vector3(0, 1.36, -0.225), Vector3(0.14, 0.10, 0.03), BLACK)
	torso.add_child(t.node(0.012, true))
	var h := MeshBuilder.new()
	h.blob(Vector3(0, 1.74, 0.01), Vector3(0.20, 0.22, 0.20), YELLOW, 0.0, 0, 2)
	h.blob(Vector3(0, 1.76, -0.10), Vector3(0.14, 0.11, 0.12), Color(0.16, 0.28, 0.32), 0.0, 0, 2)
	h.cone(Vector3(0, 1.62, -0.16), 0.06, 0.05, 0.10, 10, BLACK, Basis(Vector3.RIGHT, -PI * 0.5))
	torso.add_child(h.node(0.012, true))
	_trousers(legs, YELLOW.darkened(0.06))
	_boots(legs, BLACK)
	_gloves(arms, BLACK)
