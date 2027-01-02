extends StaticBody3D
## The steel door of an outpost. A fuse brings the power, the card opens it for
## a while. From the inside it always opens, so nobody is locked in.

const OPEN_TIME := 300.0
const COLORS := {"green_card": Color(0.22, 0.62, 0.34), "blue_card": Color(0.20, 0.42, 0.78)}

var card := "green_card"
var powered := false
var open_left := 0.0

var _leaf: Node3D
var _lamp: MeshInstance3D
var _shape := CollisionShape3D.new()


func _ready() -> void:
	collision_layer = 5
	collision_mask = 0
	_leaf = OutpostModels.door(COLORS[card])
	add_child(_leaf)
	add_child(OutpostModels.card_reader())
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 2.4, 0.2)
	_shape.shape = box
	_shape.position.y = 1.2
	add_child(_shape)
	_lamp = MeshInstance3D.new()
	var light := MeshBuilder.new()
	light.box(Vector3(-1.05, 1.46, -0.26), Vector3(0.16, 0.08, 0.03), Color.WHITE)
	_lamp.mesh = light.build()
	add_child(_lamp)
	_show_lamp()


func is_open() -> bool:
	return open_left > 0.0


func prompt() -> String:
	if is_open():
		return ""
	if _player_is_inside():
		return tr("افتح من الداخل")
	return tr("استخدم: %s") % Texts.item(card) if powered else tr("ضع الفيوز")


func interact() -> void:
	if is_open():
		return
	if _player_is_inside():
		_open()
	elif not powered:
		if not Inventory.consume("fuse"):
			_refuse(tr("الباب بلا كهرباء. تحتاج فيوزًا"))
			return
		powered = true
		Sound.play("click")
		GameEvents.show_message(tr("عادت الكهرباء. الآن البطاقة"))
	elif Inventory.consume(card):
		_open()
		GameEvents.show_message(tr("فُتح الباب. سيُغلق بعد 5 دقائق"))
	else:
		_refuse(tr("تحتاج %s") % Texts.item(card))
	_show_lamp()


func _player_is_inside() -> bool:
	return to_local(_player().global_position).z > 0.0


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player")


func _refuse(text: String) -> void:
	Sound.play("deny")
	GameEvents.show_message(text)


func _open() -> void:
	open_left = OPEN_TIME
	Sound.play("door")
	_slide()


func _slide() -> void:
	_shape.set_deferred("disabled", is_open())
	create_tween().tween_property(_leaf, "position:x", 1.55 if is_open() else 0.0, 0.8).set_trans(Tween.TRANS_QUAD)


func _process(delta: float) -> void:
	if not is_open():
		return
	open_left -= delta
	if is_open():
		return
	if _player().global_position.distance_to(global_position) < 2.5:
		open_left = 1.0  # not onto his head
		return
	open_left = 0.0
	powered = false
	_slide()
	_show_lamp()


func _show_lamp() -> void:
	var color := Color(0.3, 0.95, 0.45) if is_open() else (Color(1.0, 0.75, 0.2) if powered else Color(0.9, 0.2, 0.15))
	_lamp.material_override = MeshBuilder.material(0.0, color, 0.9)


func save_data() -> Dictionary:
	return {"powered": powered, "open_left": open_left}


func load_data(saved: Dictionary) -> void:
	powered = saved.get("powered", false) == true
	open_left = clampf(float(saved.get("open_left", 0.0)), 0.0, OPEN_TIME)
	_slide()
	_show_lamp()
