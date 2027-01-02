extends StaticBody3D
## A crate with loot. Some time after it was emptied it is there again, full.

const COMES_BACK := 900.0
const COLORS := {"station": Color(0.24, 0.44, 0.62), "depot": Color(0.20, 0.48, 0.30), "basic": Color(0.60, 0.44, 0.28),
		"armory": Color(0.62, 0.24, 0.20), "store": Color(0.50, 0.50, 0.24)}

var table := "basic"
var world: Node3D
var storage := SlotInventory.new(12, GameItems.registry())
## Seconds until it is full again; 0 = it is here.
var left := 0.0

var _rng := RandomNumberGenerator.new()
var _shape := CollisionShape3D.new()


func _ready() -> void:
	collision_layer = 5
	collision_mask = 0
	add_child(OutpostModels.crate(COLORS[table]))
	var box := BoxShape3D.new()
	box.size = Vector3(1.26, 0.8, 0.76)
	_shape.shape = box
	_shape.position.y = 0.4
	add_child(_shape)
	_rng.randomize()
	_fill()


func _fill() -> void:
	storage.load_array(LootTables.roll(table, _rng))
	_wait(0.0)


func _wait(seconds: float) -> void:
	left = seconds
	visible = left <= 0.0
	_shape.set_deferred("disabled", not visible)


func _process(delta: float) -> void:
	if left > 0.0:
		left -= delta
		if left <= 0.0:
			_fill()
	elif storage.items.is_empty() and not world.player.input_locked:  # never while it is open
		_wait(COMES_BACK)


func title() -> String:
	return tr("صندوق غنائم")


func prompt() -> String:
	return tr("افتح الصندوق")


func interact() -> void:
	GameEvents.open_storage(self)


func save_data() -> Dictionary:
	return {"items": storage.to_array(), "left": left}


func load_data(saved: Dictionary) -> void:
	if saved.get("items") is Array:
		storage.load_array(saved["items"])
	_wait(maxf(0.0, float(saved.get("left", 0.0))))
