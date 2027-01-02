class_name CreaturePose
extends RefCounted
## Moves the joints of an animal or a person. Everything is done in code: a
## stride from the walking speed, and one pose for each thing it can do.

var _model: Node3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _head: Node3D
var _tail: Node3D
var _rest_y := 0.0
var _head_rest := Vector3.ZERO
var _arm_rest := 0.0
var _stride := 0.0
var _windup := 0.0
var _strike := 0.0
var _bow_down := 0.0


func _init(model: Node3D) -> void:
	_model = model
	_rest_y = model.position.y
	for i in 4:
		var leg := model.get_node_or_null("leg%d" % i) as Node3D
		if leg != null:
			_legs.append(leg)
	for i in 2:
		var arm := model.get_node_or_null("arm%d" % i) as Node3D
		if arm != null:
			_arms.append(arm)
	_head = model.get_node("head")
	_head_rest = _head.rotation
	_tail = model.get_node_or_null("tail")
	if not _arms.is_empty():
		_arm_rest = _arms[1].rotation.x


func strike() -> void:
	_strike = 1.0


## speed: metres per second. warning: 0..1 while it is about to hit.
func animate(speed: float, warning: float, grazing: bool, delta: float) -> void:
	_stride += speed * delta * (2.6 if _model.scale.y < 1.2 else 2.0)
	_windup = move_toward(_windup, warning, delta * 5.0)
	_strike = move_toward(_strike, 0.0, delta * 3.5)
	_bow_down = move_toward(_bow_down, 1.0 if grazing else 0.0, delta * 2.0)
	var reach := clampf(speed / 5.0, 0.0, 1.0) * 0.65
	var beat := sin(_stride)
	for i in _legs.size():
		_legs[i].rotation.x = beat * reach * (1.0 if i in [0, 3] else -1.0)
	var hit := sin(_strike * PI)
	_head.rotation.x = _head_rest.x - _bow_down * 0.55
	_model.position.y = _rest_y + absf(cos(_stride)) * reach * 0.07
	if _arms.is_empty():
		# An animal crouches back first, then throws itself forward.
		_model.rotation.x = _windup * 0.20 - hit * 0.22
		_model.position.z = _windup * 0.25 - hit * 0.55
		_head.rotation.x += _windup * 0.35 - hit * 0.45
		if _tail != null:
			_tail.rotation.y = beat * 0.3
			_tail.rotation.x = -_windup * 0.6
	else:
		_arms[0].rotation.x = -beat * reach
		_arms[1].rotation.x = _arm_rest + beat * reach * 0.6 + _windup * 2.3 * (1.0 - _strike) + hit * 0.9
		_model.rotation.x = _windup * 0.10 - hit * 0.18


## Falls on its side.
func fall() -> void:
	var tween := _model.create_tween()
	tween.tween_property(_model, "rotation:z", PI * 0.5, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_model, "position:y", _rest_y + 0.18, 0.45)
	for i in _legs.size():
		tween.parallel().tween_property(_legs[i], "rotation:x", 0.35 if i < 2 else -0.3, 0.3)
