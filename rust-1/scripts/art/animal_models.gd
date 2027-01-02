class_name AnimalModels
extends RefCounted
## The animals, built with MeshBuilder. They look along -Z, feet at y = 0.
## Every animal has the joints body, head, leg0..3 (front left, front right,


## back left, back right) and tail; CreaturePose moves them.
static func eyes(b: MeshBuilder, x: float, y: float, z: float, r: float, c := Color(0.07, 0.06, 0.07)) -> void:
	for s in [-1.0, 1.0]:
		b.blob(Vector3(s * x, y, z), Vector3(r * 0.7, r, r), c, 0.0, 0, 1)
		b.blob(Vector3(s * (x + r * 0.45), y + r * 0.35, z - r * 0.45), Vector3.ONE * r * 0.32, Color(1, 1, 1), 0.0, 0, 0)


## The four legs. hoof: small dark foot, else a paw.
static func legs(root: Node3D, w: float, zf: float, zb: float, h: float, r: float, coat: Color, low: Color, hoof: bool) -> void:
	for i in 4:
		var s := -1.0 if i % 2 == 0 else 1.0
		var back := i >= 2
		var b := MeshBuilder.new()
		if back:
			b.blob(Vector3(0, -h * 0.10, 0), Vector3(r * 1.35, h * 0.30, r * 2.1), coat, 0.03, i, 1)
			b.limb(Vector3(0, -h * 0.25, -r * 0.5), Vector3(0, -h * 0.60, r * 1.3), r * 1.05, r * 0.62, coat)
			b.limb(Vector3(0, -h * 0.57, r * 1.3), Vector3(0, -h * 0.96, r * 0.6), r * 0.66, r * 0.55, low)
		else:
			b.blob(Vector3(0, -h * 0.08, 0), Vector3(r * 1.25, h * 0.26, r * 1.6), coat, 0.03, i, 1)
			b.limb(Vector3(0, -h * 0.2, 0), Vector3(0, -h * 0.56, r * 0.1), r * 0.95, r * 0.66, coat)
			b.limb(Vector3(0, -h * 0.53, r * 0.1), Vector3(0, -h * 0.96, 0), r * 0.68, r * 0.55, low)
		var fz := r * 0.6 if back else 0.0
		if hoof:
			b.cone(Vector3(0, -h, fz - r * 0.1), r * 0.85, r * 0.6, h * 0.10, 7, Color(0.18, 0.14, 0.12))
		else:
			b.blob(Vector3(0, -h + r * 0.5, fz - r * 0.55), Vector3(r * 0.95, r * 0.55, r * 1.35), low, 0.0, 0, 1)
			for t in [-0.5, 0.0, 0.5]:
				b.box(Vector3(t * r, -h + r * 0.28, fz - r * 1.85), Vector3(r * 0.22, r * 0.3, r * 0.3), Color(0.15, 0.13, 0.13))
		GameModels.joint(root, "leg%d" % i, Vector3(s * w, h, zb if back else zf), b)


static func wolf(coat := Color(0.45, 0.47, 0.52), light := Color(0.80, 0.79, 0.76), dark := Color(0.27, 0.28, 0.33), eye := Color(0.95, 0.70, 0.15)) -> Node3D:
	var n := Node3D.new()
	var b := MeshBuilder.new()
	b.blob(Vector3(0, 0.66, -0.26), Vector3(0.19, 0.235, 0.30), coat, 0.05, 1, 2)
	b.blob(Vector3(0, 0.68, 0.10), Vector3(0.155, 0.175, 0.36), coat, 0.04, 2, 2)
	b.blob(Vector3(0, 0.67, 0.38), Vector3(0.165, 0.19, 0.20), coat, 0.04, 3, 2)
	b.blob(Vector3(0, 0.55, -0.24), Vector3(0.14, 0.15, 0.26), light, 0.05, 4, 1)
	b.blob(Vector3(0, 0.79, 0.02), Vector3(0.085, 0.09, 0.46), dark, 0.06, 5, 1)
	# ruff: ragged fur around the neck
	var tilt := Basis(Vector3.RIGHT, -0.95)
	b.cone(Vector3(0, 0.68, -0.30), 0.27, 0.13, 0.36, 12, coat.darkened(0.10), tilt, 0.24)
	b.cone(Vector3(0, 0.76, -0.40), 0.215, 0.11, 0.30, 12, coat.lightened(0.10), tilt, 0.24, 0.3)
	GameModels.joint(n, "body", Vector3.ZERO, b)
	var h := MeshBuilder.new()
	h.blob(Vector3(0, 0, 0), Vector3(0.135, 0.12, 0.155), coat, 0.0, 0, 2)
	for s in [-1.0, 1.0]:
		h.blob(Vector3(s * 0.088, -0.045, -0.02), Vector3(0.07, 0.075, 0.10), light, 0.06, 3, 1)
		h.cone(Vector3(s * 0.078, 0.075, 0.03), 0.052, 0.0, 0.16, 4, dark, Basis(Vector3.BACK, -s * 0.22))
		h.cone(Vector3(s * 0.079, 0.080, 0.008), 0.030, 0.0, 0.11, 4, Color(0.72, 0.52, 0.48), Basis(Vector3.BACK, -s * 0.22))
		h.box(Vector3(s * 0.062, 0.062, -0.118), Vector3(0.065, 0.022, 0.05), dark, Basis(Vector3.BACK, s * 0.45))
	h.limb(Vector3(0, -0.022, -0.09), Vector3(0, -0.045, -0.31), 0.078, 0.045, coat.lightened(0.06), 8)
	h.limb(Vector3(0, -0.065, -0.08), Vector3(0, -0.082, -0.275), 0.062, 0.034, light, 8)
	h.blob(Vector3(0, -0.026, -0.315), Vector3(0.033, 0.027, 0.026), Color(0.10, 0.09, 0.10), 0.0, 0, 1)
	eyes(h, 0.068, 0.030, -0.128, 0.021, eye)
	GameModels.joint(n, "head", Vector3(0, 0.99, -0.64), h, 0.010)
	legs(n, 0.115, -0.33, 0.38, 0.62, 0.058, coat, light.darkened(0.05), false)
	var t := MeshBuilder.new()
	t.limb(Vector3.ZERO, Vector3(0, -0.16, 0.22), 0.045, 0.085, coat)
	t.limb(Vector3(0, -0.15, 0.21), Vector3(0, -0.36, 0.34), 0.085, 0.015, dark)
	GameModels.joint(n, "tail", Vector3(0, 0.75, 0.53), t)
	return n


static func bear(coat := Color(0.43, 0.29, 0.20)) -> Node3D:
	var n := Node3D.new()
	var light := coat.lightened(0.25)
	var b := MeshBuilder.new()
	b.blob(Vector3(0, 1.02, -0.38), Vector3(0.44, 0.48, 0.52), coat, 0.05, 1, 2)
	b.blob(Vector3(0, 1.00, 0.18), Vector3(0.43, 0.45, 0.60), coat.darkened(0.05), 0.05, 2, 2)
	b.blob(Vector3(0, 0.98, 0.60), Vector3(0.40, 0.43, 0.40), coat, 0.05, 3, 2)
	b.blob(Vector3(0, 1.38, -0.42), Vector3(0.27, 0.20, 0.34), coat.darkened(0.12), 0.07, 4, 1)
	b.cone(Vector3(0, 1.10, -0.55), 0.42, 0.23, 0.50, 12, coat.darkened(0.08), Basis(Vector3.RIGHT, -1.25), 0.16)
	GameModels.joint(n, "body", Vector3.ZERO, b, 0.018)
	var h := MeshBuilder.new()
	h.blob(Vector3.ZERO, Vector3(0.25, 0.225, 0.25), coat, 0.0, 0, 2)
	for s in [-1.0, 1.0]:
		h.blob(Vector3(s * 0.17, 0.19, 0.04), Vector3(0.085, 0.085, 0.05), coat.darkened(0.15), 0.0, 0, 1)
		h.blob(Vector3(s * 0.17, 0.185, 0.005), Vector3(0.05, 0.05, 0.03), light, 0.0, 0, 1)
		h.blob(Vector3(s * 0.15, -0.07, -0.04), Vector3(0.12, 0.13, 0.15), coat.lightened(0.05), 0.05, 2, 1)
		h.box(Vector3(s * 0.10, 0.085, -0.215), Vector3(0.10, 0.03, 0.05), coat.darkened(0.3), Basis(Vector3.BACK, s * 0.35))
	h.blob(Vector3(0, -0.06, -0.26), Vector3(0.125, 0.105, 0.17), light, 0.0, 0, 2)
	h.blob(Vector3(0, -0.01, -0.42), Vector3(0.055, 0.042, 0.035), Color(0.09, 0.08, 0.09), 0.0, 0, 1)
	h.box(Vector3(0, -0.105, -0.395), Vector3(0.09, 0.014, 0.04), Color(0.2, 0.1, 0.1))
	eyes(h, 0.098, 0.045, -0.22, 0.027)
	GameModels.joint(n, "head", Vector3(0, 1.20, -1.02), h, 0.015)
	legs(n, 0.27, -0.46, 0.58, 0.82, 0.135, coat.darkened(0.06), coat.darkened(0.2), false)
	var t := MeshBuilder.new()
	t.blob(Vector3.ZERO, Vector3(0.08, 0.08, 0.09), coat.darkened(0.1), 0.05, 1, 1)
	GameModels.joint(n, "tail", Vector3(0, 1.12, 1.0), t)
	return n


static func deer() -> Node3D:
	var n := Node3D.new()
	var coat := Color(0.68, 0.44, 0.25)
	var light := Color(0.90, 0.80, 0.64)
	var b := MeshBuilder.new()
	b.blob(Vector3(0, 1.02, -0.26), Vector3(0.20, 0.25, 0.30), coat, 0.03, 1, 2)
	b.blob(Vector3(0, 1.03, 0.10), Vector3(0.18, 0.21, 0.40), coat, 0.03, 2, 2)
	b.blob(Vector3(0, 1.06, 0.42), Vector3(0.185, 0.22, 0.22), coat, 0.03, 3, 2)
	b.blob(Vector3(0, 0.90, 0.02), Vector3(0.13, 0.12, 0.40), light, 0.03, 4, 1)
	b.blob(Vector3(0, 1.04, 0.585), Vector3(0.10, 0.14, 0.07), light, 0.04, 4, 1)
	for i in 9:
		var s := -1.0 if i % 2 == 0 else 1.0
		b.blob(Vector3(s * (0.135 + 0.012 * (i % 3)), 1.16 - 0.03 * (i % 3), -0.10 + i * 0.065), Vector3(0.018, 0.022, 0.026), light, 0.0, 0, 0)
	b.limb(Vector3(0, 1.10, -0.40), Vector3(0, 1.50, -0.66), 0.155, 0.085, coat, 9)
	b.limb(Vector3(0, 1.02, -0.46), Vector3(0, 1.43, -0.71), 0.10, 0.055, light, 7)
	GameModels.joint(n, "body", Vector3.ZERO, b)
	var h := MeshBuilder.new()
	h.blob(Vector3.ZERO, Vector3(0.095, 0.095, 0.13), coat, 0.0, 0, 2)
	h.limb(Vector3(0, -0.01, -0.07), Vector3(0, -0.075, -0.28), 0.072, 0.042, coat, 8)
	h.blob(Vector3(0, -0.085, -0.285), Vector3(0.045, 0.040, 0.045), light, 0.0, 0, 1)
	h.blob(Vector3(0, -0.070, -0.325), Vector3(0.024, 0.018, 0.014), Color(0.1, 0.08, 0.08), 0.0, 0, 1)
	eyes(h, 0.078, 0.015, -0.085, 0.023)
	var horn := Color(0.86, 0.76, 0.58)
	for s in [-1.0, 1.0]:
		h.blob(Vector3(s * 0.15, 0.045, 0.05), Vector3(0.085, 0.030, 0.045), coat.darkened(0.1), 0.0, 0, 1, Basis(Vector3.BACK, s * 0.35))
		var p := [Vector3(s * 0.045, 0.08, 0.02), Vector3(s * 0.15, 0.28, 0.10), Vector3(s * 0.25, 0.47, 0.06), Vector3(s * 0.23, 0.66, -0.06)]
		for k in 3:
			h.limb(p[k], p[k + 1], 0.024 - k * 0.005, 0.019 - k * 0.006, horn, 6)
		h.limb(p[1], p[1] + Vector3(s * 0.01, 0.13, -0.15), 0.016, 0.003, horn, 5)
		h.limb(p[2], p[2] + Vector3(s * 0.13, 0.13, -0.02), 0.014, 0.003, horn, 5)
		h.limb(p[2], p[2] + Vector3(s * 0.01, 0.10, 0.15), 0.014, 0.003, horn, 5)
	GameModels.joint(n, "head", Vector3(0, 1.57, -0.72), h, 0.009)
	legs(n, 0.115, -0.33, 0.42, 0.98, 0.050, coat, coat.darkened(0.15), true)
	var t := MeshBuilder.new()
	t.limb(Vector3.ZERO, Vector3(0, -0.13, 0.05), 0.04, 0.015, light)
	GameModels.joint(n, "tail", Vector3(0, 1.18, 0.62), t)
	return n


static func boar() -> Node3D:
	var n := Node3D.new()
	var coat := Color(0.36, 0.27, 0.23)
	var skin := Color(0.66, 0.46, 0.40)
	var b := MeshBuilder.new()
	b.blob(Vector3(0, 0.56, -0.20), Vector3(0.24, 0.29, 0.34), coat, 0.06, 1, 2)
	b.blob(Vector3(0, 0.52, 0.18), Vector3(0.215, 0.235, 0.36), coat.lightened(0.05), 0.05, 2, 2)
	for i in 8:
		b.cone(Vector3(0, 0.80 - absf(i - 2.0) * 0.022, -0.42 + i * 0.105), 0.060, 0.0, 0.17, 4, coat.darkened(0.35), Basis(Vector3.RIGHT, 0.5))
	GameModels.joint(n, "body", Vector3.ZERO, b)
	var h := MeshBuilder.new()
	h.blob(Vector3.ZERO, Vector3(0.175, 0.185, 0.22), coat.darkened(0.05), 0.04, 2, 2)
	h.limb(Vector3(0, -0.03, -0.12), Vector3(0, -0.10, -0.37), 0.125, 0.078, coat.lightened(0.08), 9)
	h.limb(Vector3(0, -0.098, -0.36), Vector3(0, -0.105, -0.395), 0.088, 0.088, skin, 10)
	for s in [-1.0, 1.0]:
		h.blob(Vector3(s * 0.032, -0.10, -0.397), Vector3(0.015, 0.021, 0.008), Color(0.2, 0.1, 0.1), 0.0, 0, 0)
		h.limb(Vector3(s * 0.085, -0.12, -0.27), Vector3(s * 0.145, -0.07, -0.35), 0.022, 0.017, Color(0.95, 0.91, 0.80), 6)
		h.limb(Vector3(s * 0.145, -0.07, -0.35), Vector3(s * 0.145, 0.04, -0.38), 0.017, 0.002, Color(0.95, 0.91, 0.80), 6)
		h.cone(Vector3(s * 0.11, 0.12, 0.02), 0.062, 0.0, 0.17, 4, coat.darkened(0.15), Basis(Vector3.BACK, -s * 0.55) * Basis(Vector3.RIGHT, -0.25))
	eyes(h, 0.105, 0.05, -0.155, 0.020)
	GameModels.joint(n, "head", Vector3(0, 0.53, -0.55), h, 0.010)
	legs(n, 0.14, -0.28, 0.34, 0.42, 0.062, coat, coat.darkened(0.25), true)
	var t := MeshBuilder.new()
	t.limb(Vector3.ZERO, Vector3(0.02, -0.14, 0.07), 0.018, 0.012, skin.darkened(0.3), 5)
	t.blob(Vector3(0.02, -0.16, 0.08), Vector3(0.03, 0.05, 0.03), coat.darkened(0.3), 0.1, 1, 0)
	GameModels.joint(n, "tail", Vector3(0, 0.62, 0.53), t)
	return n


static func rabbit(coat := Color(0.70, 0.58, 0.45)) -> Node3D:
	var n := Node3D.new()
	var light := Color(0.95, 0.92, 0.86)
	var b := MeshBuilder.new()
	b.blob(Vector3(0, 0.155, 0.06), Vector3(0.105, 0.125, 0.155), coat, 0.03, 1, 2)
	b.blob(Vector3(0, 0.16, -0.06), Vector3(0.080, 0.095, 0.10), coat, 0.03, 2, 2)
	b.blob(Vector3(0, 0.12, -0.115), Vector3(0.055, 0.07, 0.05), light, 0.04, 3, 1)
	GameModels.joint(n, "body", Vector3.ZERO, b, 0.006)
	var h := MeshBuilder.new()
	h.blob(Vector3.ZERO, Vector3(0.070, 0.068, 0.080), coat, 0.0, 0, 2)
	for s in [-1.0, 1.0]:
		h.blob(Vector3(s * 0.034, 0.145, 0.025), Vector3(0.024, 0.105, 0.016), coat.darkened(0.08), 0.0, 0, 1, Basis(Vector3.BACK, -s * 0.16) * Basis(Vector3.RIGHT, 0.2))
		h.blob(Vector3(s * 0.034, 0.145, 0.014), Vector3(0.014, 0.080, 0.010), Color(0.90, 0.66, 0.62), 0.0, 0, 1, Basis(Vector3.BACK, -s * 0.16) * Basis(Vector3.RIGHT, 0.2))
		h.blob(Vector3(s * 0.022, -0.025, -0.068), Vector3(0.024, 0.020, 0.020), light, 0.0, 0, 1)
	h.blob(Vector3(0, -0.008, -0.085), Vector3(0.011, 0.008, 0.008), Color(0.85, 0.45, 0.45), 0.0, 0, 0)
	eyes(h, 0.052, 0.015, -0.045, 0.015)
	GameModels.joint(n, "head", Vector3(0, 0.27, -0.13), h, 0.005)
	for i in 4:
		var s := -1.0 if i % 2 == 0 else 1.0
		var l := MeshBuilder.new()
		if i < 2:
			l.limb(Vector3.ZERO, Vector3(0, -0.09, -0.02), 0.024, 0.018, coat)
			l.blob(Vector3(0, -0.095, -0.035), Vector3(0.022, 0.015, 0.034), light, 0.0, 0, 1)
			GameModels.joint(n, "leg%d" % i, Vector3(s * 0.048, 0.11, -0.09), l, 0.005)
		else:
			l.blob(Vector3(0, 0, 0), Vector3(0.042, 0.075, 0.075), coat.darkened(0.06), 0.0, 0, 1)
			l.blob(Vector3(0, -0.095, -0.045), Vector3(0.027, 0.018, 0.075), light, 0.0, 0, 1)
			GameModels.joint(n, "leg%d" % i, Vector3(s * 0.085, 0.113, 0.10), l, 0.005)
	var t := MeshBuilder.new()
	t.blob(Vector3.ZERO, Vector3.ONE * 0.042, light, 0.08, 1, 1)
	GameModels.joint(n, "tail", Vector3(0, 0.17, 0.22), t, 0.005)
	return n


static func chicken() -> Node3D:
	var n := Node3D.new()
	var white := Color(0.95, 0.91, 0.82)
	var rust := Color(0.74, 0.40, 0.20)
	var red := Color(0.86, 0.20, 0.17)
	var gold := Color(0.96, 0.66, 0.18)
	var b := MeshBuilder.new()
	b.blob(Vector3(0, 0.27, 0.02), Vector3(0.115, 0.12, 0.165), rust, 0.03, 1, 2)
	b.limb(Vector3(0, 0.30, -0.08), Vector3(0, 0.45, -0.135), 0.085, 0.045, rust.lightened(0.12), 9)
	for s in [-1.0, 1.0]:
		b.blob(Vector3(s * 0.108, 0.285, 0.035), Vector3(0.026, 0.075, 0.115), rust.darkened(0.2), 0.04, 2, 1)
	for i in 5:
		b.cone(Vector3(0, 0.31, 0.12), 0.045, 0.015, 0.20, 4, [Color(0.18, 0.32, 0.30), Color(0.14, 0.22, 0.26)][i % 2], Basis(Vector3.UP, (i - 2) * 0.28) * Basis(Vector3.RIGHT, 0.75))
	GameModels.joint(n, "body", Vector3.ZERO, b, 0.006)
	var h := MeshBuilder.new()
	h.blob(Vector3.ZERO, Vector3(0.050, 0.055, 0.058), rust.lightened(0.15), 0.0, 0, 2)
	h.cone(Vector3(0, -0.005, -0.045), 0.022, 0.0, 0.055, 5, gold, Basis(Vector3.RIGHT, -PI * 0.5))
	for i in 3:
		h.blob(Vector3(0, 0.060 - absf(i - 1) * 0.008, -0.028 + i * 0.028), Vector3(0.010, 0.026, 0.017), red, 0.0, 0, 1)
	h.blob(Vector3(0, -0.045, -0.050), Vector3(0.012, 0.024, 0.012), red, 0.0, 0, 1)
	eyes(h, 0.041, 0.010, -0.027, 0.010)
	GameModels.joint(n, "head", Vector3(0, 0.50, -0.15), h, 0.005)
	for i in 2:
		var l := MeshBuilder.new()
		l.limb(Vector3.ZERO, Vector3(0, -0.16, 0), 0.013, 0.010, gold, 5)
		for a in [-0.5, 0.0, 0.5]:
			l.limb(Vector3(0, -0.155, 0), Vector3(sin(a) * 0.065, -0.165, -cos(a) * 0.065), 0.009, 0.004, gold, 4)
		GameModels.joint(n, "leg%d" % i, Vector3(-0.045 if i == 0 else 0.045, 0.17, 0.01), l, 0.004)
	GameModels.joint(n, "tail", Vector3.ZERO, MeshBuilder.new().box(Vector3(0, 0.27, 0), Vector3.ONE * 0.01, rust), 0.0)
	return n


static func crocodile() -> Node3D:
	var n := Node3D.new()
	var coat := Color(0.37, 0.45, 0.25)
	var dark := Color(0.24, 0.31, 0.18)
	var light := Color(0.78, 0.74, 0.52)
	var b := MeshBuilder.new()
	b.blob(Vector3(0, 0.31, 0.0), Vector3(0.33, 0.19, 0.78), coat, 0.03, 1, 2)
	b.blob(Vector3(0, 0.23, 0.0), Vector3(0.28, 0.13, 0.72), light, 0.02, 2, 1)
	for i in 8:
		for s in [-1.0, 1.0]:
			b.cone(Vector3(s * 0.085, 0.455 - absf(i - 3.5) * 0.020, -0.52 + i * 0.155), 0.058, 0.0, 0.105, 4, dark)
			b.cone(Vector3(s * 0.21, 0.405 - absf(i - 3.5) * 0.022, -0.47 + i * 0.145), 0.045, 0.0, 0.07, 4, dark)
	GameModels.joint(n, "body", Vector3.ZERO, b, 0.012)
	var h := MeshBuilder.new()
	h.blob(Vector3(0, 0, 0), Vector3(0.23, 0.13, 0.26), coat, 0.0, 0, 2)
	h.box(Vector3(0, 0.012, -0.42), Vector3(0.25, 0.10, 0.56), coat.lightened(0.05), Basis(Vector3.RIGHT, 0.05), 0.75)
	h.box(Vector3(0, -0.115, -0.38), Vector3(0.235, 0.06, 0.56), light.darkened(0.12), Basis(Vector3.RIGHT, -0.16))
	for i in 7:
		for s in [-1.0, 1.0]:
			h.cone(Vector3(s * 0.112, -0.025, -0.20 - i * 0.075), 0.018, 0.0, 0.055, 4, Color(0.97, 0.95, 0.86), Basis(Vector3.RIGHT, PI))
			if i < 6:
				h.cone(Vector3(s * 0.100, -0.100 - i * 0.010, -0.24 - i * 0.072), 0.016, 0.0, 0.048, 4, Color(0.97, 0.95, 0.86))
	for s in [-1.0, 1.0]:
		h.blob(Vector3(s * 0.115, 0.120, -0.08), Vector3(0.058, 0.055, 0.07), dark, 0.0, 0, 1)
		h.blob(Vector3(s * 0.06, 0.065, -0.66), Vector3(0.035, 0.026, 0.035), dark, 0.0, 0, 1)
	eyes(h, 0.140, 0.130, -0.11, 0.026, Color(0.95, 0.80, 0.20))
	GameModels.joint(n, "head", Vector3(0, 0.33, -0.86), h, 0.012)
	for i in 4:
		var s := -1.0 if i % 2 == 0 else 1.0
		var l := MeshBuilder.new()
		l.limb(Vector3.ZERO, Vector3(s * 0.22, -0.06, 0.03), 0.095, 0.070, coat)
		l.limb(Vector3(s * 0.21, -0.05, 0.03), Vector3(s * 0.25, -0.21, -0.03), 0.070, 0.050, coat.darkened(0.1))
		for t in [-0.05, 0.0, 0.05]:
			l.box(Vector3(s * 0.25 + t, -0.23, -0.10), Vector3(0.035, 0.03, 0.13), dark)
		GameModels.joint(n, "leg%d" % i, Vector3(s * 0.24, 0.26, -0.48 if i < 2 else 0.50), l, 0.010)
	var t := MeshBuilder.new()
	var pts := [Vector3.ZERO, Vector3(0.05, -0.04, 0.42), Vector3(0.20, -0.09, 0.80), Vector3(0.46, -0.13, 1.08)]
	for k in 3:
		t.limb(pts[k], pts[k + 1], 0.19 - k * 0.055, 0.135 - k * 0.055, coat.darkened(0.03 * k), 8)
	for k in 9:
		var f := k / 9.0 * 3.0
		var p: Vector3 = pts[int(f)].lerp(pts[int(f) + 1], f - int(f))
		t.cone(p + Vector3(0, 0.155 - k * 0.014, 0), 0.05, 0.0, 0.11, 4, dark)
	GameModels.joint(n, "tail", Vector3(0, 0.30, 0.62), t, 0.012)
	return n


static func make(id: String) -> Node3D:
	match id:
		"wolf": return wolf()
		"snow_wolf": return wolf(Color(0.86, 0.90, 0.95), Color(1, 1, 1), Color(0.60, 0.68, 0.78), Color(0.35, 0.70, 0.95))
		"bear": return bear()
		"deer": return deer()
		"boar": return boar()
		"rabbit": return rabbit()
		"chicken": return chicken()
		"crocodile": return crocodile()
	return null
