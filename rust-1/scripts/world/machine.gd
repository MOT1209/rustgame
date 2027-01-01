extends "res://scripts/world/oven.gd"
## Furnace and recycler: an oven with a model of its own.

const MODELS := preload("res://scripts/art/station_models.gd")


func _ready() -> void:
	collision_layer = 5
	collision_mask = 0
	add_child(MODELS.node(kind))
	for s in MODELS.shapes(kind):
		preload("res://scripts/world/station.gd")._shape(self, s)
	if kind == "recycler":
		state = OvenRules.start()
		return
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.5, 0.9)
	_light.light_color = Color(1.0, 0.55, 0.25)
	_light.omni_range = 6.0
	add_child(_light)
	var b := MeshBuilder.new()
	b.blob(Vector3.ZERO, Vector3(0.20, 0.16, 0.06), Color(1.0, 0.62, 0.18), 0.15, 2)
	_flames = Node3D.new()
	_flames.position = Vector3(0, 0.28, 0.62)
	var fire := MeshInstance3D.new()
	fire.mesh = b.build()
	fire.material_override = MeshBuilder.material(0.0, Color(1.0, 0.5, 0.1), 0.9)
	_flames.add_child(fire)
	add_child(_flames)
