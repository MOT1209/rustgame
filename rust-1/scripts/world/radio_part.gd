extends StaticBody3D
## A part of the radio that lies around. It is gone once the journal has it.

var item := ""
var journal: Journal

var _model: Node3D


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	_model = ItemModels.node(item)
	add_child(_model)
	var shape := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.6
	shape.shape = ball
	add_child(shape)
	var light := OmniLight3D.new()
	light.position.y = 0.8
	light.light_color = Color(0.55, 0.85, 1.0)
	light.omni_range = 4.0
	add_child(light)


func _process(delta: float) -> void:
	_model.rotation.y += delta * 0.8
	if item in journal.parts:  # a loaded game
		queue_free()


func prompt() -> String:
	return tr("خذ: %s") % Texts.item(item)


func interact() -> void:
	GameEvents.notify_deed("part:" + item)
	queue_free()
