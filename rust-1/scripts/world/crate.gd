extends StaticBody3D
## A crate with loot. Some time after it was emptied it is full again.

const COMES_BACK := 900.0
const COLORS := {"basic": Color(0.60, 0.44, 0.28), "station": Color(0.24, 0.44, 0.62), "relay": Color(0.20, 0.48, 0.30),
		"good": Color(0.30, 0.40, 0.28), "best": Color(0.62, 0.24, 0.20)}

var tier := "basic"
var storage := SlotInventory.new(12, GameItems.registry())
var left := 0.0  # seconds until it is full again, 0 = it is here

var _rng := RandomNumberGenerator.new()
var _shape: CollisionShape3D


func _ready() -> void:
	_rng.randomize()
	collision_layer = 5
	collision_mask = 0
	var color: Color = COLORS[tier]
	var b := MeshBuilder.new()
	b.box(Vector3(0, 0.35, 0), Vector3(1.2, 0.7, 0.7), color)
	b.box(Vector3(0, 0.74, 0), Vector3(1.26, 0.1, 0.76), color.darkened(0.25))
	for x in [-0.42, 0.42]:
		b.box(Vector3(x, 0.4, 0.36), Vector3(0.1, 0.78, 0.05), Color(0.75, 0.68, 0.35))
	b.box(Vector3(0, 0.56, 0.37), Vector3(0.18, 0.16, 0.05), Color(0.80, 0.78, 0.70))
	add_child(b.node(0.02))
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.26, 0.8, 0.76)
	_shape.shape = box
	_shape.position.y = 0.4
	add_child(_shape)
	fill()


func fill() -> void:
	storage.load_array(LootTables.roll(tier, _rng))
	_appear(0.0)


func _appear(wait: float) -> void:
	left = wait
	visible = wait <= 0.0
	_shape.set_deferred("disabled", not visible)


func _process(delta: float) -> void:
	if left > 0.0:
		left -= delta
		if left <= 0.0:
			fill()
	elif storage.items.is_empty():
		_appear(COMES_BACK)


func title() -> String:
	return "صندوق غنائم"


func prompt() -> String:
	return "فتح الصندوق"


func interact() -> void:
	GameEvents.open_storage(self)


func save_data() -> Dictionary:
	return {"items": storage.to_array(), "left": left}


func load_data(data: Dictionary) -> void:
	storage.load_array(data.get("items", []))
	_appear(maxf(0.0, float(data.get("left", 0.0))))
