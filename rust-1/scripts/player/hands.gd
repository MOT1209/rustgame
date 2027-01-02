extends Node3D
## The arm seen in first person, and what it holds.

const REST := Vector3(0.30, -0.27, -0.52)
const AIM := Vector3(0.13, -0.16, -0.50)
## The long things are held by the handle.
const LONG := ["stone_hatchet", "stone_pickaxe", "iron_axe", "iron_pickaxe", "hammer", "spear", "bow",
		"club", "sword", "machete", "torch"]

## The item that is shown; "" is the empty fist.
var item := "-"

var _arm: MeshInstance3D
var _node: Node3D
var _shield: Node3D
var _swing := 0.0
var _draw := 0.0


func _ready() -> void:
	name = "Hands"
	show_skin(GameModels.SKIN)
	hold("")


func show_skin(skin: Color) -> void:
	if _arm:
		_arm.queue_free()
	_arm = GameModels.show(GameModels.forearm(skin), 0.006)
	_arm.rotation = Vector3(0.35, 0.30, 0)
	_arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_arm)


func hold(id: String) -> void:
	if id == item:
		return
	item = id
	if _node:
		_node.queue_free()
		_node = null
	if id.is_empty():
		return
	_node = ItemModels.node(id)
	if id == "rock":
		_node.scale = Vector3.ONE * 0.085
		_node.position = Vector3(-0.01, 0.03, -0.05)
	elif id == "building_plan":
		_node.scale = Vector3.ONE * 0.24
		_node.position = Vector3(-0.05, 0.07, -0.08)
		_node.rotation = Vector3(1.0, 0.25, 0)
	elif id == "crossbow":
		_node.scale = Vector3.ONE * 0.62
		_node.position = Vector3(-0.02, 0.10, -0.12)
	elif id == "pistol":
		_node.position = Vector3(-0.02, 0.12, -0.10)
	elif id in LONG:
		_node.rotation = Vector3(-0.42, 0.10, 0.12)
		_node.position = Vector3(-0.01, 0.09, -0.04)
		_node.scale = Vector3.ONE * 0.8
	else:
		_node = _small(_node)
	add_child(_node)
	_no_shadow(_node)


## The models come in very different sizes.
func _small(model: Node3D) -> Node3D:
	var box := ItemIcons._bounds(model, Transform3D.IDENTITY)
	var size := 0.20 / maxf(box.get_longest_axis_size(), 0.001)
	var holder := Node3D.new()
	holder.add_child(model)
	model.position -= box.get_center()
	holder.scale = Vector3.ONE * size
	holder.position = Vector3(-0.02, 0.10, -0.06)
	holder.rotation = Vector3(-0.25, 0.5, 0.08)
	return holder


func show_shield(on: bool) -> void:
	if on == (_shield != null):
		return
	if not on:
		_shield.queue_free()
		_shield = null
		return
	_shield = ItemModels.node("shield")
	_shield.scale = Vector3.ONE * 0.42
	_shield.position = Vector3(-0.60, -0.16, -0.08)
	_shield.rotation = Vector3(0.1, 0.35, 0)
	add_child(_shield)
	_no_shadow(_shield)


static func _no_shadow(model: Node3D) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false) + ([model] if model is MeshInstance3D else []):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func chop() -> void:
	_swing = 1.0


## sway: from the walking. drawn: how far the bow is drawn, 0..1.
func animate(sway: Vector3, drawn: float, delta: float) -> void:
	_swing = move_toward(_swing, 0.0, delta * 2.8)
	_draw = move_toward(_draw, drawn, delta * 6.0)
	var chop_now := sin(_swing * PI)
	var forward := Vector3(-0.14, 0.05, -0.16)
	var turn := Vector3(-1.0, 0.35, 0.15)
	if item == "spear":  # a spear thrusts
		forward = Vector3(-0.12, 0.10, -0.75)
		turn = Vector3(-0.75, 0.05, 0.0)
	position = REST.lerp(AIM, _draw) - sway * 0.7 + forward * chop_now + Vector3(0, 0, 0.10) * _draw
	rotation = turn * chop_now + Vector3(0.38, -0.10, -0.10) * _draw
