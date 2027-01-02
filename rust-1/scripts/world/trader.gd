extends StaticBody3D
## The old trader in front of his hut. He buys, sells and has small jobs.

const TradeMenu := preload("res://scripts/ui/trade_menu.gd")

var _model: Node3D
var _time := 0.0


func _ready() -> void:
	name = "Trader"
	collision_layer = 5
	collision_mask = 0
	_model = PeopleModels.make("trader")
	add_child(_model)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 1.9, 0.8)
	shape.shape = box
	shape.position.y = 0.95
	add_child(shape)


func _process(delta: float) -> void:
	_time += delta
	_model.get_node("torso").rotation.y = sin(_time * 0.7) * 0.06
	_model.get_node("arm0").rotation.x = sin(_time * 1.1) * 0.08
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var way := player.global_position - global_position
	if way.length() < 9.0:
		rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), delta * 3.0)


func prompt() -> String:
	return tr("تحدث مع التاجر")


func interact() -> void:
	get_parent().add_child(TradeMenu.new())
