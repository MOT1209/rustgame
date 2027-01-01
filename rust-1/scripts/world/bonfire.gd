extends "res://scripts/world/oven.gd"
## The campfire. It warms, cooks meat and burns wood; a new one burns one night.

const FIRST_FUEL := 340.0


func _init() -> void:
	kind = "campfire"
	state = OvenRules.start(FIRST_FUEL)


func _ready() -> void:
	_light = $BonfireLight
	var b := MeshBuilder.new()
	for i in 5:
		var a := i * 1.26
		b.cone(Vector3(cos(a) * 0.14, 0.18, sin(a) * 0.14), 0.13, 0.0, 0.55 + 0.16 * (i % 2), 6, Color(1.0, 0.55 + 0.08 * i, 0.15))
	_flames = MeshInstance3D.new()
	_flames.mesh = b.build()
	_flames.material_override = MeshBuilder.material(0.0, Color(1.0, 0.5, 0.1), 0.9)
	_flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flames)
