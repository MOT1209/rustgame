extends Fixture
## A double gate in the palisade.

const OPEN_ANGLE := 1.5

var is_open := false
var _leaves: Array[Node3D] = []


func _build() -> void:
	add_child(FortModels.gate_frame())
	for s in [-1.0, 1.0]:
		_add_box(self, Vector3(s * 1.75, 1.75, 0), Vector3(0.45, 3.5, 0.45))
		var hinge := Node3D.new()
		hinge.position.x = s * 1.52
		add_child(hinge)
		var leaf := StaticBody3D.new()
		leaf.collision_layer = 5
		leaf.collision_mask = 0
		leaf.set_meta("piece", self)
		leaf.add_child(FortModels.gate_leaf(s))
		_add_box(leaf, Vector3(-s * 0.74, 1.48, 0), Vector3(1.46, 2.8, 0.14))
		hinge.add_child(leaf)
		_leaves.append(hinge)
	_swing(0.0)


func _swing(time: float) -> void:
	for i in 2:
		var angle := OPEN_ANGLE * (-1.0 if i == 0 else 1.0) if is_open else 0.0
		if time <= 0.0:
			_leaves[i].rotation.y = angle
		else:
			create_tween().tween_property(_leaves[i], "rotation:y", angle, time)


func prompt() -> String:
	return tr("أغلق البوابة") if is_open else tr("افتح البوابة")


func interact() -> void:
	is_open = not is_open
	Sound.play_at("door", global_position)
	_swing(0.35)


func save_data() -> Dictionary:
	return super().merged({"open": is_open})


func load_data(saved: Dictionary) -> void:
	super(saved)
	is_open = saved.get("open", false) == true
	_swing(0.0)
