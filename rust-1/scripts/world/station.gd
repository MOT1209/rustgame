extends StaticBody3D
## Furniture and machines the player places: benches, bed, shelf, lantern,
## rug, fence, gate, and the sack that lies where the player died.

const MODELS := preload("res://scripts/art/station_models.gd")
const NAMES := {"shelf": "الرف", "sack": "حقيبتك"}

var kind := ""
var storage: SlotInventory
var is_open := false

var _leaf: Node3D


static func make(of: String) -> Node3D:
	var node: Node3D
	if of == "furnace" or of == "recycler":
		node = load("res://scripts/world/machine.gd").new()
	else:
		node = load("res://scripts/world/station.gd").new()
	node.kind = of
	if of == "shelf":
		node.storage = SlotInventory.new(24, GameItems.registry())
	elif of == "sack":
		node.storage = SlotInventory.new(Inventory.BACKPACK_CAPACITY + 7, GameItems.registry())
	return node


func _ready() -> void:
	collision_layer = 5
	collision_mask = 0
	add_child(MODELS.node(kind))
	for s in MODELS.shapes(kind):
		_shape(self, s)
	match kind:
		"workbench", "workbench2":
			add_to_group("workbench")
		"research_table":
			add_to_group("research")
		"bed", "rug":
			add_to_group("comfort")
		"lantern":
			var light := OmniLight3D.new()
			light.position.y = 0.45
			light.light_color = Color(1.0, 0.78, 0.48)
			light.light_energy = 1.6
			light.omni_range = 9.0
			light.add_to_group("far_light")
			add_child(light)
		"fence_gate":
			_hang_gate()


static func _shape(body: Node3D, s: Array) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = s[1]
	shape.shape = box
	shape.position = s[0]
	body.add_child(shape)


func level() -> int:
	return {"workbench": 1, "workbench2": 2}.get(kind, 0)


func _hang_gate() -> void:
	_leaf = Node3D.new()
	_leaf.position = Vector3(-1.5, 0, 0)
	add_child(_leaf)
	var body := StaticBody3D.new()
	body.collision_layer = 5
	body.collision_mask = 0
	body.set_meta("piece", self)
	body.add_child(MODELS.node("gate_leaf"))
	_shape(body, [Vector3(1.5, 1.6, 0), Vector3(2.9, 3.1, 0.2)])
	_leaf.add_child(body)
	_leaf.rotation.y = 1.7 if is_open else 0.0


func title() -> String:
	return NAMES.get(kind, Texts.item(kind))


func prompt() -> String:
	if storage != null:
		return "فتح " + title()
	match kind:
		"bed":
			return "العودة هنا بعد الموت"
		"fence_gate":
			return "إغلاق البوابة" if is_open else "فتح البوابة"
		"workbench", "workbench2":
			return "التصنيع هنا"
		"research_table":
			return "تعلّم وصفة"
	return ""


func interact() -> void:
	if storage != null:
		GameEvents.open_storage(self)
		return
	match kind:
		"bed":
			get_tree().call_group("player", "set_home", global_position + Vector3(0, 0.6, 0))
		"fence_gate":
			is_open = not is_open
			create_tween().tween_property(_leaf, "rotation:y", 1.7 if is_open else 0.0, 0.3)
		"workbench", "workbench2", "research_table":
			GameEvents.open_crafting()


func save_data() -> Dictionary:
	return {"items": storage.to_array() if storage else [], "open": is_open}


func load_data(data: Dictionary) -> void:
	is_open = data.get("open", false) == true
	if _leaf:
		_leaf.rotation.y = 1.7 if is_open else 0.0


## The sack disappears once it is empty.
func _process(_delta: float) -> void:
	if kind == "sack" and storage.items.is_empty():
		queue_free()
	else:
		set_process(kind == "sack")
