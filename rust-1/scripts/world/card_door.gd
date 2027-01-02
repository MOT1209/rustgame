extends StaticBody3D
## The steel door of a place: put a fuse into the box, hold the card to the
## reader, and it stays open for a while.

const OPEN_TIME := 300.0
const COLORS := {"green_card": Color(0.22, 0.62, 0.34), "blue_card": Color(0.20, 0.42, 0.78)}
const NAMES := {"green_card": "البطاقة الخضراء", "blue_card": "البطاقة الزرقاء"}

var card := "green_card"
var powered := false
var open_left := 0.0

var _leaf: Node3D
var _lamp: MeshInstance3D


func _ready() -> void:
	collision_layer = 5
	collision_mask = 0
	_leaf = Node3D.new()
	add_child(_leaf)
	var b := MeshBuilder.new()
	b.box(Vector3(0, 1.2, 0), Vector3(1.5, 2.4, 0.14), COLORS[card])
	for y in [0.5, 1.9]:
		b.box(Vector3(0, y, 0), Vector3(1.3, 0.08, 0.20), COLORS[card].darkened(0.3))
	b.box(Vector3(0.5, 1.2, 0), Vector3(0.10, 0.34, 0.26), Color(0.75, 0.76, 0.78))
	_leaf.add_child(b.node(0.02))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 2.4, 0.2)
	shape.shape = box
	shape.position.y = 1.2
	shape.name = "Shape"
	add_child(shape)
	var r := MeshBuilder.new()
	r.box(Vector3(-1.05, 1.35, -0.14), Vector3(0.30, 0.42, 0.12), Color(0.16, 0.17, 0.19))
	r.box(Vector3(-1.05, 1.20, -0.21), Vector3(0.20, 0.05, 0.03), Color(0.75, 0.68, 0.35))
	add_child(r.node(0.015))
	_lamp = MeshInstance3D.new()
	var l := MeshBuilder.new()
	l.box(Vector3(-1.05, 1.46, -0.21), Vector3(0.16, 0.08, 0.03), Color.WHITE)
	_lamp.mesh = l.build()
	add_child(_lamp)
	_show_lamp()


func _show_lamp() -> void:
	var color := Color(0.3, 0.95, 0.45) if is_open() else (Color(1.0, 0.75, 0.2) if powered else Color(0.9, 0.2, 0.15))
	_lamp.material_override = MeshBuilder.material(0.0, color, 0.9)


func is_open() -> bool:
	return open_left > 0.0


func prompt() -> String:
	if is_open():
		return ""
	return "إدخال %s" % NAMES[card] if powered else "وضع فيوز"


func save_data() -> Dictionary:
	return {"powered": powered, "left": open_left}


func load_data(data: Variant) -> void:
	if data is Dictionary:
		powered = data.get("powered", false) == true
		open_left = clampf(float(data.get("left", 0.0)), 0.0, OPEN_TIME)
		if is_open():
			_slide(true)
		_show_lamp()


## For a loaded game: open without a fuse and a card.
func let_out() -> void:
	if not is_open():
		open_left = 60.0
		_slide(true)
		_show_lamp()


func interact() -> void:
	if is_open():
		return
	if not powered:
		if not Inventory.consume("fuse"):
			_refuse("القارئ بلا كهرباء. تحتاج فيوزًا")
			return
		powered = true
		Sfx.play("click", global_position)
		GameEvents.show_message("عاد الضوء. الآن %s" % NAMES[card])
	elif not Inventory.consume(card):
		_refuse("تحتاج %s" % NAMES[card])
	else:
		open_left = OPEN_TIME
		Sfx.play("card", global_position)
		GameEvents.show_message("فُتح الباب لمدة 5 دقائق")
		_slide(true)
	_show_lamp()


func _refuse(text: String) -> void:
	Sfx.play("deny", global_position)
	GameEvents.show_message(text)


func _slide(up: bool) -> void:
	get_node("Shape").set_deferred("disabled", up)
	create_tween().tween_property(_leaf, "position:x", 1.55 if up else 0.0, 0.8).set_trans(Tween.TRANS_QUAD)


func _process(delta: float) -> void:
	if not is_open():
		return
	open_left -= delta
	# Nobody is locked in.
	if open_left <= 0.0:
		var player: Node3D = get_tree().get_first_node_in_group("player")
		if player != null and player.global_position.distance_to(global_position) < 11.0:
			open_left = 5.0
			return
		powered = false
		_slide(false)
		_show_lamp()
