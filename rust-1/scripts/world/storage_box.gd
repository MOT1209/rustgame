extends StaticBody3D
## A wooden box with 12 slots.

const Storage := preload("res://scripts/core/storage_inventory.gd")
const Items := preload("res://scripts/core/items.gd")

var storage: StorageInventory = Storage.new([], Items.registry(), 12)


func _ready() -> void:
	collision_layer = 5
	collision_mask = 0
	add_child(ItemModels.node("wooden_box"))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.28, 0.95, 0.88)
	shape.shape = box
	shape.position.y = 0.47
	add_child(shape)


func title() -> String:
	return "صندوق"


func prompt() -> String:
	return "F  فتح الصندوق"


func interact() -> void:
	GameEvents.open_storage(self)
