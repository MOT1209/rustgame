class_name PeopleModels
extends RefCounted
## Dressed people, built with MeshBuilder. They look along -Z, feet at y = 0.
## Joints: torso, head, arm0/arm1 (left, right), leg0/leg1.


## who: the skin and hair of a certain person in these clothes (see Looks).
static func make(id: String, who := {}) -> Node3D:
	var d := _dressed(id)
	d.merge(who, true)
	return human(d)


static func _dressed(id: String) -> Dictionary:
	match id:
		"cloth": return {"skin": Color(0.80, 0.56, 0.40), "hair": Color(0.24, 0.15, 0.10), "beard": true, "top": Color(0.80, 0.74, 0.60), "pants": Color(0.47, 0.38, 0.28), "boots": Color(0.36, 0.25, 0.17), "rope": true}
		"leather": return {"skin": Color(0.66, 0.44, 0.30), "hair": Color(0.13, 0.09, 0.08), "long": true, "slim": true, "top": Color(0.55, 0.34, 0.20), "pants": Color(0.33, 0.36, 0.28), "boots": Color(0.27, 0.19, 0.14), "fur": Color(0.84, 0.78, 0.68), "strap": true, "pads": Color(0.42, 0.26, 0.16)}
		"armor": return {"skin": Color(0.80, 0.56, 0.40), "hair": Color(0.24, 0.15, 0.10), "top": Color(0.33, 0.35, 0.38), "pants": Color(0.30, 0.28, 0.27), "boots": Color(0.24, 0.22, 0.22), "plates": Color(0.62, 0.67, 0.73), "helmet": Color(0.62, 0.67, 0.73)}
		"winter": return {"skin": Color(0.88, 0.68, 0.54), "hair": Color(0.45, 0.22, 0.12), "long": true, "slim": true, "top": Color(0.25, 0.44, 0.52), "pants": Color(0.35, 0.33, 0.36), "boots": Color(0.42, 0.30, 0.22), "fur": Color(0.95, 0.94, 0.92), "hood": Color(0.25, 0.44, 0.52), "coat": true}
		"trader": return {"skin": Color(0.72, 0.50, 0.36), "hair": Color(0.85, 0.83, 0.80), "beard": true, "top": Color(0.72, 0.30, 0.22), "pants": Color(0.44, 0.36, 0.26), "boots": Color(0.30, 0.21, 0.15), "hat": Color(0.82, 0.68, 0.42), "pack": true, "strap": true, "coat": true}
		"raider": return {"skin": Color(0.74, 0.52, 0.40), "hair": Color(0.15, 0.12, 0.12), "top": Color(0.27, 0.25, 0.27), "pants": Color(0.35, 0.29, 0.24), "boots": Color(0.20, 0.17, 0.16), "scarf": Color(0.76, 0.20, 0.16), "hood": Color(0.27, 0.25, 0.27), "spikes": true, "strap": true, "tool": "stone_hatchet"}
		"brute": return {"skin": Color(0.62, 0.45, 0.38), "hair": Color(0.15, 0.12, 0.12), "top": Color(0.45, 0.24, 0.18), "pants": Color(0.25, 0.24, 0.26), "boots": Color(0.18, 0.16, 0.16), "plates": Color(0.52, 0.36, 0.28), "mask": Color(0.48, 0.50, 0.54), "spikes": true, "wide": 1.28, "tool": "club"}
		"hazmat": return {"skin": Color(0.80, 0.56, 0.40), "hair": Color(0.24, 0.15, 0.10), "top": Color(0.92, 0.76, 0.20), "pants": Color(0.86, 0.70, 0.18), "boots": Color(0.20, 0.21, 0.24), "hood": Color(0.92, 0.76, 0.20), "visor": Color(0.55, 0.80, 0.88)}
		"scientist": return {"skin": Color(0.74, 0.52, 0.40), "hair": Color(0.15, 0.12, 0.12), "top": Color(0.84, 0.88, 0.90), "pants": Color(0.30, 0.42, 0.55), "boots": Color(0.16, 0.18, 0.22), "hood": Color(0.84, 0.88, 0.90), "visor": Color(0.90, 0.45, 0.20), "strap": true, "tool": "pistol"}
	return {}


static func human(d: Dictionary) -> Node3D:
	var n := Node3D.new()
	var w: float = d.get("wide", 1.0) * (0.88 if d.get("slim", false) else 1.0)
	var skin: Color = d["skin"]
	var top: Color = d["top"]
	var pants: Color = d["pants"]
	var boots: Color = d["boots"]
	var hair: Color = d["hair"]
	# --- torso ---
	var t := MeshBuilder.new()
	t.blob(Vector3(0, 1.32, 0), Vector3(0.245 * w, 0.215, 0.165 * w), top, 0.03, 2, 2)
	t.blob(Vector3(0, 1.10, 0), Vector3(0.195 * w, 0.20, 0.145 * w), top, 0.03, 3, 2)
	t.cone(Vector3(0, 0.86, 0), 0.235 * w, 0.19 * w, 0.20, 12, top.darkened(0.06), Basis.IDENTITY, 0.10)
	t.cone(Vector3(0, 0.99, 0), 0.205 * w, 0.205 * w, 0.055, 12, Color(0.30, 0.20, 0.13) if not d.get("rope", false) else Color(0.80, 0.68, 0.45))
	t.box(Vector3(0, 1.015, -0.20 * w), Vector3(0.075, 0.065, 0.03), Color(0.82, 0.70, 0.35))
	t.cone(Vector3(0, 1.46, 0), 0.080, 0.070, 0.12, 8, skin)
	t.cone(Vector3(0, 1.44, 0), 0.135 * w, 0.095, 0.07, 10, top.darkened(0.18))
	if d.get("coat", false):
		t.cone(Vector3(0, 0.56, 0), 0.30 * w, 0.20 * w, 0.44, 12, top.darkened(0.04), Basis.IDENTITY, 0.06)
	if d.get("strap", false):
		for z in [-0.155, 0.155]:
			t.box(Vector3(0.0, 1.24, z * w), Vector3(0.055, 0.60, 0.035), Color(0.33, 0.22, 0.14), Basis(Vector3.BACK, 0.62))
	if d.has("fur"):
		t.cone(Vector3(0, 1.40, 0), 0.225 * w, 0.115, 0.13, 14, d["fur"], Basis.IDENTITY, 0.18)
	if d.has("plates"):
		var p: Color = d["plates"]
		t.box(Vector3(0, 1.32, -0.135 * w), Vector3(0.36 * w, 0.28, 0.10), p, Basis(Vector3.RIGHT, 0.06), 0.86)
		t.box(Vector3(0, 1.32, 0.135 * w), Vector3(0.36 * w, 0.28, 0.10), p.darkened(0.1), Basis.IDENTITY, 0.86)
		t.box(Vector3(0, 1.12, -0.145 * w), Vector3(0.28 * w, 0.11, 0.06), p.darkened(0.15))
		for x in [-0.13, 0.13]:
			for y in [1.22, 1.42]:
				t.blob(Vector3(x * w, y, -0.193 * w), Vector3.ONE * 0.016, Color(0.30, 0.28, 0.28), 0.0, 0, 0)
	if d.has("scarf"):
		t.cone(Vector3(0, 1.43, 0), 0.155, 0.12, 0.11, 10, d["scarf"], Basis.IDENTITY, 0.1)
		t.box(Vector3(0.07, 1.33, -0.175 * w), Vector3(0.08, 0.24, 0.03), d["scarf"].darkened(0.12), Basis(Vector3.BACK, 0.12))
	if d.get("pack", false):
		t.box(Vector3(0, 1.28, 0.32), Vector3(0.44, 0.58, 0.26), Color(0.42, 0.45, 0.26), Basis.IDENTITY, 0.9)
		t.box(Vector3(0, 1.58, 0.31), Vector3(0.46, 0.09, 0.28), Color(0.33, 0.36, 0.20))
		t.cone(Vector3(-0.31, 1.70, 0.31), 0.085, 0.085, 0.62, 10, Color(0.70, 0.60, 0.42), Basis(Vector3.BACK, -PI * 0.5))
		t.box(Vector3(0.27, 1.16, 0.32), Vector3(0.11, 0.20, 0.17), Color(0.52, 0.34, 0.20))
		t.cone(Vector3(-0.28, 1.00, 0.34), 0.06, 0.06, 0.16, 8, Color(0.58, 0.60, 0.64))
	var torso := GameModels.joint(n, "torso", Vector3.ZERO, t)
	# --- head ---
	var h := MeshBuilder.new()
	h.blob(Vector3.ZERO, Vector3(0.118, 0.145, 0.130), skin, 0.0, 0, 2)
	h.box(Vector3(0, -0.012, -0.133), Vector3(0.030, 0.050, 0.040), skin.lightened(0.07), Basis(Vector3.RIGHT, -0.2))
	for s in [-1.0, 1.0]:
		h.blob(Vector3(s * 0.116, 0.0, 0.01), Vector3(0.016, 0.032, 0.022), skin.darkened(0.08), 0.0, 0, 1)
		h.blob(Vector3(s * 0.045, 0.022, -0.116), Vector3(0.021, 0.017, 0.012), Color(0.96, 0.95, 0.92), 0.0, 0, 1)
		h.blob(Vector3(s * 0.043, 0.022, -0.126), Vector3(0.010, 0.014, 0.008), Color(0.12, 0.09, 0.09), 0.0, 0, 1)
		h.box(Vector3(s * 0.046, 0.053, -0.118), Vector3(0.048, 0.013, 0.022), hair.darkened(0.1), Basis(Vector3.BACK, s * 0.14))
	h.box(Vector3(0, -0.065, -0.112), Vector3(0.045, 0.009, 0.015), skin.darkened(0.35))
	if d.get("beard", false):
		h.blob(Vector3(0, -0.088, -0.050), Vector3(0.100, 0.082, 0.092), hair, 0.07, 6, 1)
		h.box(Vector3(0, -0.050, -0.132), Vector3(0.075, 0.020, 0.020), hair)
	if not d.has("helmet") and not d.has("hood"):
		h.blob(Vector3(0, 0.075, 0.025), Vector3(0.132, 0.098, 0.138), hair, 0.08, 4, 1)
		h.blob(Vector3(0, 0.0, 0.065), Vector3(0.126, 0.130, 0.090), hair, 0.06, 5, 1)
	if d.get("long", false):
		if not d.has("hood"):
			h.limb(Vector3(0, 0.05, 0.12), Vector3(0, -0.24, 0.19), 0.055, 0.02, hair, 7)
			h.blob(Vector3(0, 0.055, 0.135), Vector3(0.045, 0.04, 0.035), Color(0.76, 0.28, 0.20), 0.0, 0, 1)
		for s in [-1.0, 1.0]:
			h.blob(Vector3(s * 0.105, 0.0, -0.055), Vector3(0.028, 0.085, 0.030), hair, 0.05, 2, 1)
	if d.has("hood"):
		var hc: Color = d["hood"]
		h.blob(Vector3(0, 0.030, 0.045), Vector3(0.165, 0.185, 0.155), hc, 0.0 if d.has("visor") else 0.03, 4, 2)
		if not d.has("visor"):
			h.cone(Vector3(0, 0.12, 0.10), 0.11, 0.0, 0.20, 7, hc, Basis(Vector3.RIGHT, 1.1))
		if d.has("fur"):
			for i in 13:
				var a := -0.9 + i * (PI + 1.8) / 12.0
				h.blob(Vector3(cos(a) * 0.140, sin(a) * 0.160 + 0.015, -0.055), Vector3.ONE * 0.036, d["fur"], 0.1, i, 0)
		else:
			for i in 11:
				var a := -0.9 + i * (PI + 1.8) / 10.0
				h.blob(Vector3(cos(a) * 0.135, sin(a) * 0.155 + 0.015, -0.060), Vector3(0.040, 0.040, 0.030), hc.darkened(0.15), 0.0, i, 0)
	if d.has("scarf"):
		h.blob(Vector3(0, -0.070, -0.050), Vector3(0.118, 0.080, 0.100), d["scarf"], 0.03, 6, 1)
	if d.has("helmet"):
		var c: Color = d["helmet"]
		h.cone(Vector3(0, 0.045, 0.005), 0.160, 0.115, 0.095, 12, c)
		h.cone(Vector3(0, 0.140, 0.005), 0.115, 0.0, 0.050, 12, c)
		h.cone(Vector3(0, 0.030, 0.005), 0.170, 0.170, 0.030, 12, c.darkened(0.25))
		h.box(Vector3(0, -0.005, -0.160), Vector3(0.030, 0.100, 0.018), c.darkened(0.15))
		for s in [-1.0, 1.0]:
			h.box(Vector3(s * 0.132, -0.045, -0.02), Vector3(0.022, 0.150, 0.120), c.darkened(0.1))
	if d.has("mask"):
		var c: Color = d["mask"]
		h.box(Vector3(0, -0.005, -0.105), Vector3(0.235, 0.260, 0.100), c, Basis.IDENTITY, 0.92)
		h.box(Vector3(0, 0.030, -0.158), Vector3(0.170, 0.028, 0.010), Color(0.08, 0.06, 0.07))
		for s in [-1.0, 1.0]:
			h.blob(Vector3(s * 0.045, 0.030, -0.162), Vector3(0.012, 0.010, 0.006), Color(1.0, 0.35, 0.15), 0.0, 0, 0)
		for x in [-0.05, 0.0, 0.05]:
			h.box(Vector3(x, -0.075, -0.158), Vector3(0.018, 0.060, 0.010), Color(0.08, 0.06, 0.07))
		h.blob(Vector3(0, 0.02, 0.05), Vector3(0.135, 0.150, 0.130), Color(0.20, 0.17, 0.17), 0.04, 4, 1)
	if d.has("visor"):
		h.blob(Vector3(0, 0.0, -0.075), Vector3(0.112, 0.120, 0.085), d["visor"], 0.0, 0, 2)
		h.cone(Vector3(0, -0.095, -0.130), 0.045, 0.040, 0.07, 9, Color(0.20, 0.21, 0.24), Basis(Vector3.RIGHT, -PI * 0.5))
	if d.has("hat"):
		var c: Color = d["hat"]
		h.cone(Vector3(0, 0.075, 0.01), 0.300, 0.285, 0.018, 14, c, Basis(Vector3.RIGHT, -0.06))
		h.cone(Vector3(0, 0.090, 0.01), 0.145, 0.110, 0.120, 12, c.lightened(0.06), Basis(Vector3.RIGHT, -0.06))
		h.cone(Vector3(0, 0.090, 0.01), 0.150, 0.145, 0.032, 12, Color(0.55, 0.20, 0.16), Basis(Vector3.RIGHT, -0.06))
	GameModels.joint(n, "head", Vector3(0, 1.70, 0), h, 0.009)
	# --- limbs ---
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var a := MeshBuilder.new()
		var bare: bool = d.get("rope", false)
		a.blob(Vector3(0, -0.03, 0), Vector3(0.090, 0.090, 0.092) * w, top, 0.02, 1, 1)
		a.limb(Vector3(0, 0, 0), Vector3(s * 0.02, -0.28, 0), 0.078 * w, 0.060 * w, top, 8)
		a.limb(Vector3(s * 0.02, -0.26, 0), Vector3(s * 0.01, -0.52, -0.05), 0.060 * w, 0.046 * w, skin if bare else top.darkened(0.06), 8)
		a.blob(Vector3(s * 0.01, -0.575, -0.06), Vector3(0.050, 0.060, 0.052) * w, skin.lightened(0.04) if not d.has("fur") and not d.has("plates") else boots, 0.0, 0, 1)
		a.cone(Vector3(s * 0.012, -0.525, -0.05), 0.058 * w, 0.056 * w, 0.045, 8, boots)
		if d.has("plates") or d.has("pads"):
			var c: Color = d.get("plates", d.get("pads", boots))
			a.cone(Vector3(s * 0.005, -0.11, 0), 0.135 * w, 0.075 * w, 0.15, 9, c, Basis(Vector3.BACK, s * 0.22))
			a.cone(Vector3(s * 0.014, -0.47, -0.04), 0.062 * w, 0.072 * w, 0.17, 8, c.darkened(0.1))
		if d.get("spikes", false):
			for k in 3:
				a.cone(Vector3(s * 0.05, 0.035, (k - 1) * 0.055), 0.022, 0.0, 0.11, 5, Color(0.72, 0.70, 0.66), Basis(Vector3.BACK, -s * 0.5) * Basis(Vector3.RIGHT, (k - 1) * 0.3))
		var arm := GameModels.joint(n, "arm%d" % i, Vector3(s * 0.285 * w, 1.42, 0), a)
		arm.rotation = Vector3(0, 0, s * 0.10)
		var l := MeshBuilder.new()
		l.limb(Vector3(0, 0.02, 0), Vector3(0, -0.40, 0), 0.112 * w, 0.080 * w, pants, 9)
		l.limb(Vector3(0, -0.38, 0), Vector3(0, -0.72, 0.01), 0.080 * w, 0.060 * w, pants.darkened(0.05), 9)
		l.limb(Vector3(0, -0.80, 0.01), Vector3(0, -0.55, 0.01), 0.072 * w, 0.085 * w, boots, 9)
		l.box(Vector3(0, -0.825, -0.045), Vector3(0.125 * w, 0.085, 0.27), boots.darkened(0.08), Basis.IDENTITY, 0.85)
		if d.has("plates"):
			l.box(Vector3(0, -0.40, -0.085), Vector3(0.13, 0.13, 0.05), d["plates"])
			l.box(Vector3(0, -0.62, -0.085), Vector3(0.11, 0.22, 0.04), d["plates"].darkened(0.1))
		GameModels.joint(n, "leg%d" % i, Vector3(s * 0.105 * w, 0.87, 0), l)
	if d.has("tool"):
		_arm(n, d["tool"])
	return n


## Puts a tool into the right hand.
static func _arm(n: Node3D, id: String) -> void:
	var tool := ItemModels.node(id)
	var arm: Node3D = n.get_node("arm1")
	arm.rotation = Vector3(0.45, 0, 0.12)
	tool.position = Vector3(0.0, -0.60, -0.10)
	tool.rotation = Vector3(-1.05, 0, 0)
	if id == "pistol":  # held forward
		arm.rotation = Vector3(1.35, 0, 0.0)
		tool.position = Vector3(0.0, -0.66, -0.06)
		tool.rotation = Vector3(-PI * 0.5, 0, 0)
	if id == "club":  # the brute drags something heavier
		tool.scale = Vector3.ONE * 1.35
		tool.rotation = Vector3(-1.9, 0, 0.2)
	arm.add_child(tool)
