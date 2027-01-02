extends SceneTree
## Concept pictures for the development plan, made with the game's own tools.
const OUT := "user://concept_img/"
const FUR := {"wolf": Color(0.45,0.46,0.50), "bear": Color(0.36,0.24,0.16), "deer": Color(0.62,0.42,0.25), "boar": Color(0.33,0.26,0.23)}
var stage: Node3D
var cam: Camera3D
func _initialize() -> void: _run()
func _wait(n: int) -> void:
	for i in n: await process_frame
func _snap(n: String) -> void:
	await _wait(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + n + ".png")
	print("shot ", n)
func _studio() -> void:
	stage = Node3D.new(); root.add_child(stage)
	var we := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.83,0.88,0.90)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(0.8,0.85,0.95); e.ambient_light_energy = 0.42
	we.environment = e; stage.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.85, PI + 0.55, 0); sun.light_energy = 0.6; sun.shadow_enabled = true; stage.add_child(sun)
	var g := MeshBuilder.new(); g.box(Vector3(0,-0.1,0), Vector3(90,0.2,90), Color(0.38,0.46,0.27)); stage.add_child(g.node(0.0))
	cam = Camera3D.new(); cam.fov = 32; stage.add_child(cam); cam.make_current()
func _look(from: Vector3, at: Vector3) -> void: cam.look_at_from_position(from, at)
func _put(n: Node3D, p: Vector3, turn := 0.0) -> Node3D:
	stage.add_child(n); n.position = p; n.rotation.y = turn; return n
func _clear() -> void:
	for c in stage.get_children():
		if c.has_meta("s"): c.queue_free()
	await _wait(2)
func _s(n: Node3D, p: Vector3, turn := 0.0) -> Node3D:
	n.set_meta("s", 1); return _put(n, p, turn)

# ---- characters
func _dress(kind: String, p: Vector3, turn: float) -> void:
	var s: Node3D = load("res://scripts/player/survivor.gd").new()
	_s(s, p, turn)
	s._arms[1].get_child(1).visible = kind != "hazmat"
	s._arms[0].rotation.z = -0.10; s._arms[1].rotation.z = 0.10; s._arms[1].rotation.x = 0.35
	if kind == "now": return
	var t := MeshBuilder.new(); var h := MeshBuilder.new()
	var top := Color(0.50,0.40,0.30); var leg := Color(0.38,0.34,0.30); var boot := Color(0.22,0.17,0.14); var glove := Color(0.30,0.22,0.16)
	match kind:
		"cloth": top = Color(0.70,0.62,0.47); leg = Color(0.52,0.45,0.35)
		"hide": top = Color(0.46,0.29,0.18); leg = Color(0.38,0.25,0.17)
		"metal": top = Color(0.28,0.32,0.30); leg = Color(0.25,0.27,0.30)
		"hazmat": top = Color(0.90,0.74,0.20); leg = Color(0.86,0.70,0.18); boot = Color(0.15,0.16,0.17); glove = boot
	s._torso.get_child(1).visible = false
	for x in [-0.264,0.264]: t.blob(Vector3(x,1.455,0), Vector3(0.135,0.125,0.135), top,0.0,0,2)
	t.blob(Vector3(0,1.07,0), Vector3(0.235,0.24,0.165), top, 0.0,0,2)
	t.blob(Vector3(0,1.34,0), Vector3(0.31,0.255,0.235), top, 0.0,0,2)
	t.cone(Vector3(0,0.78,0), 0.26, 0.22, 0.22, 12, top.darkened(0.08))
	t.cone(Vector3(0,0.95,0), 0.232,0.232,0.06,12, Color(0.20,0.15,0.11))
	t.box(Vector3(0,0.98,-0.225), Vector3(0.08,0.07,0.03), Color(0.75,0.68,0.45))
	t.cone(Vector3(0,1.50,0), 0.12,0.10,0.08,10, top.darkened(0.2))
	if kind == "cloth":
		for i in 3: t.box(Vector3(-0.12+0.12*i,1.15+0.09*i,-0.205), Vector3(0.11,0.10,0.09), top.lightened(0.12*i-0.1), Basis(Vector3.BACK,0.3*i))
		h.blob(Vector3(0,1.80,0.02), Vector3(0.15,0.12,0.155), Color(0.60,0.28,0.20),0.04,1,2)
		h.box(Vector3(0,1.77,-0.01), Vector3(0.27,0.05,0.28), Color(0.45,0.19,0.14))
	elif kind == "hide":
		for x in [-0.27,0.27]: t.blob(Vector3(x,1.50,0), Vector3(0.14,0.10,0.14), Color(0.70,0.60,0.46),0.18,3,2)
		t.box(Vector3(0,1.25,-0.215), Vector3(0.05,0.42,0.06), Color(0.75,0.62,0.42))
		for i in 4: t.box(Vector3(0,1.09+i*0.11,-0.24), Vector3(0.16,0.02,0.02), Color(0.82,0.72,0.52))
		t.box(Vector3(0,1.28,0.27), Vector3(0.34,0.42,0.18), Color(0.34,0.28,0.18))
		h.blob(Vector3(0,1.83,0.03), Vector3(0.165,0.13,0.17), Color(0.45,0.46,0.50),0.08,2,2)
		for x in [-0.09,0.09]: h.cone(Vector3(x,1.92,0.0),0.045,0.0,0.12,5,Color(0.38,0.39,0.43))
	elif kind == "metal":
		var steel := Color(0.58,0.62,0.66)
		t.box(Vector3(0,1.32,-0.235), Vector3(0.42,0.36,0.06), steel, Basis(Vector3.RIGHT,0.08), 1.1)
		t.box(Vector3(0,1.07,-0.19), Vector3(0.34,0.13,0.05), steel.darkened(0.15))
		t.box(Vector3(0,1.28,0.21), Vector3(0.42,0.42,0.06), steel.darkened(0.2))
		for x in [-0.15,0.15]:
			for y in [1.20,1.44]: t.box(Vector3(x,y,-0.275), Vector3(0.03,0.03,0.02), steel.lightened(0.4))
		for x in [-0.32,0.32]: t.box(Vector3(x,1.50,0), Vector3(0.19,0.09,0.24), Color(0.78,0.36,0.18), Basis(Vector3.BACK,-0.35*signf(x)))
		h.blob(Vector3(0,1.76,0), Vector3(0.165,0.185,0.18), steel,0.0,0,2)
		h.box(Vector3(0,1.755,-0.165), Vector3(0.23,0.035,0.05), Color(0.05,0.05,0.06))
		h.box(Vector3(0,1.64,-0.16), Vector3(0.05,0.14,0.05), steel.darkened(0.25))
		h.box(Vector3(0,1.90,0), Vector3(0.05,0.10,0.30), Color(0.78,0.36,0.18))
	elif kind == "hazmat":
		h.blob(Vector3(0,1.74,0.01), Vector3(0.20,0.22,0.20), top,0.0,0,2)
		h.blob(Vector3(0,1.76,-0.10), Vector3(0.14,0.11,0.12), Color(0.16,0.28,0.32),0.0,0,2)
		h.cone(Vector3(0,1.62,-0.16),0.06,0.05,0.10,10,Color(0.2,0.21,0.22),Basis(Vector3.RIGHT,-PI*0.5))
		for x in [-0.13,0.13]: t.cone(Vector3(x,1.02,0.26),0.095,0.095,0.48,10,Color(0.30,0.42,0.36))
		t.box(Vector3(0.0,1.36,-0.235), Vector3(0.14,0.10,0.03), Color(0.12,0.12,0.12))
	s._torso.add_child(t.node(0.012,true)); s._torso.add_child(h.node(0.012, kind == "hazmat"))
	for i in 2:
		var l := MeshBuilder.new()
		l.blob(Vector3(0,-0.20,0), Vector3(0.118,0.27,0.125), leg,0.0,0,2)
		l.blob(Vector3(0,-0.56,0.01), Vector3(0.090,0.25,0.098), leg,0.0,0,2)
		l.blob(Vector3(0,-0.80,-0.05), Vector3(0.082,0.075,0.155), boot,0.0,0,2)
		l.cone(Vector3(0,-0.80,0.0),0.088,0.092,0.20,10,boot)
		if kind == "metal": l.box(Vector3(0,-0.42,-0.10),Vector3(0.14,0.13,0.05),Color(0.58,0.62,0.66)); l.box(Vector3(0,-0.20,-0.12),Vector3(0.16,0.20,0.04),Color(0.78,0.36,0.18))
		s._legs[i].add_child(l.node(0.012,true))
		var a := MeshBuilder.new()
		a.blob(Vector3(0,-0.14,0), Vector3(0.092,0.19,0.096), top,0.0,0,2)
		a.blob(Vector3(0,-0.40,-0.02), Vector3(0.072,0.18,0.075), top.darkened(0.06),0.0,0,2)
		a.blob(Vector3(0,-0.61,-0.04), Vector3(0.060,0.070,0.066), glove,0.0,0,2)
		if kind == "metal": a.box(Vector3(0,-0.42,-0.05),Vector3(0.12,0.20,0.10),Color(0.58,0.62,0.66))
		s._arms[i].add_child(a.node(0.012,true))

# ---- animals, looking towards -z
func _animal(k: String) -> Node3D:
	var b := MeshBuilder.new(); var c: Color = FUR[k]; var dark := c.darkened(0.35); var pale := c.lightened(0.28); var ink := Color(0.06,0.05,0.05)
	var hgt: float = {"wolf":0.78,"bear":1.05,"deer":1.10,"boar":0.58}[k]
	var long: float = {"wolf":0.42,"bear":0.62,"deer":0.48,"boar":0.40}[k]
	var wide: float = {"wolf":0.19,"bear":0.42,"deer":0.20,"boar":0.25}[k]
	b.blob(Vector3(0,hgt,-long*0.65), Vector3(wide*1.1,wide*1.35,long*0.75), c,0.05,1,2)
	b.blob(Vector3(0,hgt*0.98,long*0.55), Vector3(wide,wide*1.15,long*0.78), c.darkened(0.06),0.05,2,2)
	b.blob(Vector3(0,hgt-wide*0.55,0), Vector3(wide*0.8,wide*0.7,long), pale,0.03,3,2)
	if k in ["wolf","bear","boar"]: b.blob(Vector3(0,hgt+wide*0.85,-long*0.6), Vector3(wide*0.75,wide*0.62,long*0.75), dark,0.16,4,2)
	for x in [-1.0,1.0]:
		for z in [-long*0.95, long*0.95]:
			var r: float = {"wolf":0.060,"bear":0.15,"deer":0.045,"boar":0.060}[k]
			b.cone(Vector3(x*wide*0.72,0.05,z), r*0.75, r*1.45, hgt*0.95, 8, c.darkened(0.12))
			b.blob(Vector3(x*wide*0.72,0.05,z-r*0.6), Vector3(r*1.15,0.055,r*1.7), dark,0.0,0,1)
	var head := Vector3(0,hgt+0.20,-long*1.75)
	match k:
		"wolf":
			b.cone(Vector3(0,hgt+0.02,-long*1.0),0.19,0.13,0.36,9,c,Basis(Vector3.RIGHT,-0.95))
			b.blob(head,Vector3(0.13,0.125,0.16),c,0.03,5,2)
			b.box(head+Vector3(0,-0.035,-0.20),Vector3(0.10,0.09,0.20),pale)
			b.box(head+Vector3(0,0.0,-0.30),Vector3(0.05,0.04,0.03),ink)
			for x in [-0.075,0.075]: b.cone(head+Vector3(x,0.08,0.03),0.048,0.0,0.15,5,dark); b.box(head+Vector3(x*0.85,0.045,-0.135),Vector3(0.03,0.025,0.03),Color(0.95,0.72,0.20))
			b.cone(Vector3(0,hgt+0.05,long*1.15),0.045,0.10,0.48,7,dark,Basis(Vector3.RIGHT,2.25))
		"bear":
			head = Vector3(0,hgt+0.22,-long*1.75)
			b.cone(Vector3(0,hgt+0.05,-long*0.9),0.36,0.24,0.50,10,c,Basis(Vector3.RIGHT,-1.1))
			b.blob(head,Vector3(0.24,0.22,0.24),c,0.03,5,2)
			b.box(head+Vector3(0,-0.06,-0.27),Vector3(0.18,0.15,0.20),pale); b.box(head+Vector3(0,0.0,-0.375),Vector3(0.09,0.06,0.03),ink)
			for x in [-0.17,0.17]: b.blob(head+Vector3(x,0.18,0.04),Vector3(0.075,0.075,0.04),dark,0.0,0,1); b.box(head+Vector3(x*0.6,0.05,-0.215),Vector3(0.035,0.035,0.03),ink)
		"deer":
			head = Vector3(0,hgt+0.58,-long*1.65)
			b.cone(Vector3(0,hgt+0.05,-long*0.95),0.15,0.085,0.66,9,c,Basis(Vector3.RIGHT,-0.52))
			b.blob(head,Vector3(0.095,0.10,0.14),c,0.0,5,2); b.box(head+Vector3(0,-0.03,-0.17),Vector3(0.08,0.08,0.17),pale); b.box(head+Vector3(0,0,-0.26),Vector3(0.05,0.035,0.03),ink)
			for x in [-1.0,1.0]:
				b.blob(head+Vector3(x*0.13,0.06,0.05),Vector3(0.09,0.04,0.03),c,0.0,0,1); b.box(head+Vector3(x*0.085,0.03,-0.07),Vector3(0.02,0.03,0.03),ink)
				var horn := Color(0.86,0.78,0.62)
				b.cone(head+Vector3(x*0.05,0.08,0.02),0.022,0.016,0.42,5,horn,Basis(Vector3.BACK,-x*0.5))
				for i in 3: b.cone(head+Vector3(x*(0.10+0.07*i),0.20+0.12*i,0.02),0.015,0.0,0.20,5,horn,Basis(Vector3.RIGHT,-0.6)*Basis(Vector3.BACK,-x*0.15))
			b.blob(Vector3(0,hgt+0.06,long*1.25),Vector3(0.05,0.09,0.05),Color(0.95,0.93,0.88),0.0,0,1)
		"boar":
			head = Vector3(0,hgt+0.02,-long*1.75)
			b.blob(head+Vector3(0,0,0.08),Vector3(0.19,0.20,0.25),c,0.04,5,2); b.cone(head+Vector3(0,-0.04,-0.12),0.11,0.075,0.20,9,pale,Basis(Vector3.RIGHT,-PI*0.5)); b.cone(head+Vector3(0,-0.04,-0.32),0.078,0.078,0.02,9,Color(0.72,0.50,0.46),Basis(Vector3.RIGHT,-PI*0.5))
			for x in [-1.0,1.0]: b.cone(head+Vector3(x*0.10,0.14,0.05),0.05,0.0,0.13,5,dark); b.cone(head+Vector3(x*0.10,-0.08,-0.22),0.022,0.0,0.13,5,Color(0.95,0.92,0.82),Basis(Vector3.BACK,-x*0.5)); b.box(head+Vector3(x*0.14,0.05,-0.08),Vector3(0.025,0.025,0.03),ink)
	return b.node(0.018, true)

func _tri(tier: Color) -> Node3D:
	var b := MeshBuilder.new(); var a := Vector3(-1.5,0,0); var c := Vector3(1.5,0,0); var d := Vector3(0,0,-2.6); var dn := Vector3(0,-0.9,0); var m := Vector3(0,-0.45,-0.9)
	b.tri(a,c,d,tier,m); b.tri(a+dn,c+dn,d+dn,tier,m)
	for pr in [[a,c],[c,d],[d,a]]: b.quad(pr[0],pr[1],pr[1]+dn,pr[0]+dn,tier.darkened(0.2),m)
	return b.node(0.03)
func _custom(kind: String) -> Node3D:
	var b := MeshBuilder.new(); var st := BuildingModels.STONE; var tin := BuildingModels.TIN; var wd := BuildingModels.WOOD
	match kind:
		"half": for i in 3: b.box(Vector3(0,0.25+i*0.48,0),Vector3(2.9,0.44,0.26),st.darkened(0.07*(i%2)))
		"garage":
			for x in [-1.42,1.42]: b.box(Vector3(x,1.5,0),Vector3(0.18,3,0.3),tin.darkened(0.3))
			b.box(Vector3(0,2.88,0),Vector3(2.9,0.24,0.34),tin.darkened(0.3))
			for i in 8: b.box(Vector3(0,0.18+i*0.335,0),Vector3(2.66,0.30,0.12+0.05*(i%2)),tin.darkened(0.08*(i%2)))
			b.box(Vector3(0,0.9,-0.12),Vector3(0.3,0.1,0.1),Color(0.78,0.36,0.18))
		"fence":
			for i in 9:
				var x := -2.6+i*0.65; b.cone(Vector3(x,0,0),0.30,0.26,3.9+0.25*(i%2),8,wd.darkened(0.08*(i%3))); b.cone(Vector3(x,3.9+0.25*(i%2),0),0.26,0.0,0.6,8,wd.lightened(0.15))
			for y in [0.9,2.8]: b.box(Vector3(0,y,-0.28),Vector3(5.8,0.2,0.14),BuildingModels.DARK)
		"bench":
			b.box(Vector3(0,0.88,0),Vector3(1.9,0.10,0.8),wd); b.box(Vector3(0,0.35,0),Vector3(1.7,0.06,0.6),BuildingModels.DARK)
			for x in [-0.85,0.85]:
				for z in [-0.32,0.32]: b.box(Vector3(x,0.43,z),Vector3(0.10,0.86,0.10),BuildingModels.DARK)
			b.box(Vector3(0,1.45,0.36),Vector3(1.9,0.9,0.06),wd.darkened(0.15))
			b.box(Vector3(-0.55,1.02,-0.1),Vector3(0.34,0.18,0.24),tin); b.box(Vector3(-0.30,1.08,-0.1),Vector3(0.16,0.09,0.12),tin.darkened(0.2))
			for i in 4: b.box(Vector3(-0.3+i*0.28,1.5,0.31),Vector3(0.05,0.42,0.04),[tin,Color(0.78,0.36,0.18),st,tin][i]); b.box(Vector3(-0.3+i*0.28,1.72,0.31),Vector3(0.16,0.08,0.05),tin.darkened(0.25))
			b.box(Vector3(0.5,0.95,-0.1),Vector3(0.5,0.02,0.36),Color(0.28,0.50,0.76))
		"tower":
			var red := Color(0.72,0.28,0.18)
			for x in [-1.0,1.0]:
				for z in [-1.0,1.0]: b.cone(Vector3(x*1.7,0,z*1.7),0.13,0.10,9.3,6,red,Basis(Vector3(z,0,-x).normalized(),-0.155))
			for i in 5:
				var w := 3.2-i*0.46; var y := 1.2+i*1.7
				for z in [-1.0,1.0]: b.box(Vector3(0,y,z*w*0.5),Vector3(w,0.10,0.10),red.darkened(0.15)); b.box(Vector3(z*w*0.5,y,0),Vector3(0.10,0.10,w),red.darkened(0.15))
			b.box(Vector3(0,9.1,0),Vector3(2.0,0.15,2.0),tin.darkened(0.3))
			b.cone(Vector3(0,9.2,0),0.06,0.03,2.6,6,tin)
			b.blob(Vector3(0.5,9.9,-0.7),Vector3(0.75,0.75,0.22),Color(0.88,0.89,0.88),0.0,0,2)
		"bunker":
			b.box(Vector3(0,1.6,0),Vector3(7,3.2,4.5),Color(0.52,0.54,0.50)); b.box(Vector3(0,3.3,0),Vector3(7.4,0.35,4.9),Color(0.40,0.42,0.39))
			b.box(Vector3(-1.2,1.2,-2.27),Vector3(1.5,2.4,0.12),Color(0.20,0.48,0.30)); b.box(Vector3(-0.15,1.3,-2.30),Vector3(0.28,0.4,0.12),Color(0.15,0.16,0.17)); b.box(Vector3(-0.15,1.38,-2.37),Vector3(0.14,0.08,0.03),Color(0.35,0.95,0.45))
			for i in 3: b.box(Vector3(1.2+i*0.8,2.1,-2.27),Vector3(0.55,0.5,0.08),Color(0.13,0.18,0.20))
		"crate":
			b.box(Vector3(0,0.35,0),Vector3(1.2,0.7,0.7),Color(0.30,0.40,0.28)); b.box(Vector3(0,0.74,0),Vector3(1.26,0.1,0.76),Color(0.22,0.30,0.21))
			for x in [-0.42,0.42]: b.box(Vector3(x,0.4,-0.36),Vector3(0.1,0.78,0.05),Color(0.75,0.68,0.35))
	return b.node(0.03)

func _model(piece: String, tier: String, p: Vector3, turn := 0.0) -> void:
	_s(GameModels.show(BuildingModels.mesh(piece,tier),0.03), p, turn)

func _run() -> void:
	await process_frame
	_studio()
	_dress("now", Vector3.ZERO, 0.0)
	_look(Vector3(0.9,1.5,-4.2), Vector3(0,0.98,0)); await _snap("char_now"); await _clear()
	var ks := ["cloth","hide","metal","hazmat"]
	for i in 4: _dress(ks[i], Vector3(1.8-i*1.2,0,0), 0.0)
	_look(Vector3(0,1.5,-5.6), Vector3(0,1.02,0)); await _snap("char_new"); await _clear()
	var x := 3.2
	for k in ["bear","deer","wolf","boar"]:
		_s(_animal(k), Vector3(x,0,0), 0.85); x -= {"bear":2.35,"deer":2.0,"wolf":1.9,"boar":1}[k]
	_look(Vector3(0,2.3,-9.6), Vector3(0,0.85,0)); await _snap("animals"); await _clear()
	var ts := ["Twig","Wood","Stone","SheetMetal","Armored"]
	for i in 5: _model("wall", ts[i], Vector3(7.0-i*3.5,0,0))
	_look(Vector3(0,3.0,-17.5), Vector3(0,1.4,0)); await _snap("tiers_now"); await _clear()
	_s(_tri(BuildingModels.STONE), Vector3(8.6,0.9,0), 0.35); _s(_custom("half"), Vector3(5.0,0,0), 0.15); _s(_custom("garage"), Vector3(1.4,0,0), 0.15); _s(_custom("bench"), Vector3(-1.6,0,-0.3), 0.1); _s(_custom("fence"), Vector3(-6.2,0,0.5), 0.1)
	_look(Vector3(0.8,5.0,-19.5), Vector3(0.8,1.6,0)); await _snap("pieces_new"); await _clear()
	# a compact base: now and proposed
	for big in [false, true]:
		var y := 0.55
		if not big:
			_model("foundation","Wood",Vector3(0,y,0)); _model("wall","Wood",Vector3(0,y,1.5)); _model("door","Wood",Vector3(0,y,-1.5),PI); _model("window","Wood",Vector3(1.5,y,0),PI*0.5); _model("wall","Wood",Vector3(-1.5,y,0),PI*0.5); _model("roof","Wood",Vector3(0,y+3,0),PI)
			_look(Vector3(5.5,4.6,-12.5), Vector3(0,2.5,0)); await _snap("base_now"); await _clear()
		else:
			for ix in 3:
				for iz in 2: _model("foundation","Stone",Vector3((ix-1)*3,y,iz*3))
			for ix in 3:
				if ix == 1: _s(_custom("garage"),Vector3(0,y,-1.5))
				else: _model("window" if ix == 2 else "wall","Stone",Vector3((ix-1)*3,y,-1.5),PI)
			for iz in 2: _model("wall","Stone",Vector3(4.5,y,iz*3),PI*0.5); _model("wall","Stone",Vector3(-4.5,y,iz*3),PI*0.5)
			for ix in 3:
				for iz in 2: _model("floor","Stone",Vector3((ix-1)*3,y+3,iz*3))
			for ix in 2: _model("window","SheetMetal",Vector3(ix*3,y+3,1.5-3*0),PI); _model("roof","SheetMetal",Vector3(ix*3,y+6,3),PI)
			_model("wall","SheetMetal",Vector3(4.5,y+3,3),PI*0.5); _model("wall","SheetMetal",Vector3(-1.5,y+3,3),PI*0.5)
			for ix in 3: _s(_custom("half"),Vector3((ix-1)*3,y+3,-1.4))
			_s(_custom("fence"),Vector3(-8.2,0,-1.0),0.1); _s(_custom("fence"),Vector3(8.4,0,1.5),-0.5)
			_s(_custom("crate"),Vector3(3.2,0,-4.2),0.3)
			_look(Vector3(10.5,7.5,-21), Vector3(0,3.1,0)); await _snap("base_new"); await _clear()
	_s(_custom("bunker"),Vector3(1.5,0,2)); _s(_custom("tower"),Vector3(-6,0,4),0.3); _s(_custom("crate"),Vector3(4.6,0,-2.4),0.4); _s(_custom("crate"),Vector3(-1.6,0,-2.6),-0.3)
	for i in 3: _s(GameModels.show(GameModels.barrel([Color(0.75,0.28,0.20),Color(0.24,0.44,0.62),Color(0.80,0.62,0.22)][i]),0.02),Vector3(6.2-i*0.95,0,-0.9-0.4*(i%2)))
	_dress("hazmat",Vector3(1.4,0,-3.2),0.4)
	_look(Vector3(6,5.2,-23), Vector3(-1.2,4.2,0)); await _snap("monument"); await _clear()
	quit()
