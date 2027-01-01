extends StaticBody3D
## What the player lost when he died, or what was in a box that broke. One
## press takes everything back; the empty bag disappears.

const Items := preload("res://scripts/core/items.gd")

var storage := SlotInventory.new(60, Items.registry())


func _ready() -> void:
	collision_layer = 4  # can be looked at, does not block the way
	collision_mask = 0
	var model := ItemModels.node("backpack")
	model.position.y = 0.35
	model.rotation = Vector3(-0.5, 0.4, 0)
	add_child(model)
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.6
	shape.shape = ball
	shape.position.y = 0.4
	add_child(shape)
	var light := OmniLight3D.new()
	light.position.y = 1.0
	light.light_color = Color(1.0, 0.85, 0.45)
	light.omni_range = 5.0
	add_child(light)


func prompt() -> String:
	return tr("استرجع أغراضك")


func interact() -> void:
	for item in storage.to_array():
		storage.remove(item["id"], Inventory.add_up_to(item["id"], item["count"]))
	if storage.items.is_empty():
		GameEvents.show_message(tr("استرجعت كل أغراضك"))
		queue_free()
	else:
		GameEvents.show_message(tr("الحقيبة ممتلئة! بقي شيء هنا"))


func save_data() -> Dictionary:
	return {"items": storage.to_array()}


func load_data(saved: Dictionary) -> void:
	if saved.get("items") is Array:
		storage.load_array(saved["items"])
