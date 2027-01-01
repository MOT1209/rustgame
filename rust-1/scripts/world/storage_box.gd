extends StaticBody3D
## A wooden box with 12 slots.

const Items := preload("res://scripts/core/items.gd")

var storage := SlotInventory.new(12, Items.registry())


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
	return "فتح الصندوق"


func interact() -> void:
	GameEvents.open_storage(self)
