extends Node3D
## The survivor's body (third person). Built in code and animated in code:
## the limbs swing with the walking speed, the right arm chops.

const LEATHER := Color(0.45, 0.29, 0.18)
const Hands := preload("res://scripts/player/hands.gd")

var look: Dictionary = Looks.FIRST

var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _torso: Node3D
var _tool: Node3D
var _shield: Node3D
var _suit := ""
var _stride := 0.0
var _swing := 0.0


func _ready() -> void:
	_build_bare()


## Changes the whole body: "" is the man in a loincloth, else see PeopleModels.
func wear(suit: String) -> void:
	if suit != _suit:
		_suit = suit
		_rebuild()


## Another person (see Looks) in the same clothes.
func set_look(new_look: Dictionary) -> void:
	look = new_look
	_rebuild()


func _rebuild() -> void:
	for child in get_children():
		child.queue_free()
	_legs.clear()
	_arms.clear()
	_tool = null
	_shield = null
	if _suit.is_empty():
		_build_bare()
		return
	var body := PeopleModels.make(_suit, Looks.person(look))
	add_child(body)
	_torso = body.get_node("torso")
	for i in 2:
		_legs.append(body.get_node("leg%d" % i))
		_arms.append(body.get_node("arm%d" % i))


func _build_bare() -> void:
	var skin: Color = Looks.SKINS[look["skin"]]
	var woman: bool = look["woman"]
	var wide := 0.90 if woman else 1.0
	_torso = Node3D.new()
	add_child(_torso)

	var body := MeshBuilder.new()
	body.blob(Vector3(0, 1.08, 0), Vector3(0.20, 0.22, 0.13), skin, 0.0, 0, 2)
	body.blob(Vector3(0, 1.34, 0), Vector3(0.27 * wide, 0.22, 0.16), skin, 0.0, 0, 2)
	for x in [-0.11, 0.11]:
		if not woman:
			body.blob(Vector3(x, 1.38, -0.10), Vector3(0.12, 0.09, 0.07), skin.lightened(0.05), 0.0, 0, 2)
		body.blob(Vector3(x * 2.4 * wide, 1.46, 0), Vector3(0.11, 0.10, 0.11) * wide, skin, 0.0, 0, 2)
	body.cone(Vector3(0, 1.48, 0), 0.075, 0.065, 0.14, 8, skin)
	_torso.add_child(body.node(0.012, true))

	var clothes := MeshBuilder.new()
	clothes.cone(Vector3(0, 0.76, 0), 0.25, 0.205, 0.24, 14, LEATHER, Basis.IDENTITY, 0.10)
	clothes.cone(Vector3(0, 0.97, 0), 0.215, 0.215, 0.06, 12, LEATHER.darkened(0.35))
	clothes.box(Vector3(0, 0.99, -0.21), Vector3(0.08, 0.07, 0.03), Color(0.82, 0.70, 0.35))
	if woman:  # a leather shirt
		clothes.blob(Vector3(0, 1.33, -0.01), Vector3(0.258, 0.17, 0.185), LEATHER.lightened(0.1), 0.0, 0, 2)
		clothes.cone(Vector3(0, 0.99, 0), 0.212, 0.225, 0.26, 12, LEATHER.lightened(0.1))
	else:
		for z in [-0.155, 0.155]:
			clothes.box(Vector3(0.02, 1.27, z), Vector3(0.06, 0.62, 0.03), LEATHER, Basis(Vector3.BACK, 0.62))
	_torso.add_child(clothes.node(0.012))

	var head := MeshBuilder.new()
	head.blob(Vector3(0, 1.72, 0), Vector3(0.115, 0.145, 0.13), skin, 0.0, 0, 2)
	head.box(Vector3(0, 1.71, -0.135), Vector3(0.032, 0.055, 0.04), skin.lightened(0.05))
	_torso.add_child(head.node(0.012, true))
	var hair: Color = Looks.HAIRS[look["hair"]]
	var face := MeshBuilder.new()
	face.blob(Vector3(0, 1.80, 0.03), Vector3(0.128, 0.095, 0.135), hair, 0.10, 4, 1)
	if woman:
		face.blob(Vector3(0, 1.72, 0.085), Vector3(0.120, 0.150, 0.075), hair, 0.08, 5, 1)
		face.cone(Vector3(0, 1.42, 0.135), 0.030, 0.060, 0.30, 7, hair)
	elif look["beard"]:
		face.blob(Vector3(0, 1.63, -0.055), Vector3(0.095, 0.080, 0.090), hair, 0.10, 6, 1)
	for x in [-0.045, 0.045]:
		face.box(Vector3(x, 1.745, -0.122), Vector3(0.026, 0.030, 0.012), Color(0.08, 0.07, 0.08))
		face.box(Vector3(x, 1.775, -0.120), Vector3(0.050, 0.014, 0.020), hair)
	_torso.add_child(face.node(0.010))

	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.11, 0.86, 0)
		var limb := MeshBuilder.new()
		limb.blob(Vector3(0, -0.20, 0), Vector3(0.095, 0.24, 0.10), skin, 0.0, 0, 2)
		limb.blob(Vector3(0, -0.58, 0.01), Vector3(0.068, 0.24, 0.075), skin, 0.0, 0, 2)
		limb.blob(Vector3(0, -0.81, -0.05), Vector3(0.062, 0.05, 0.13), LEATHER, 0.0, 0, 2)
		leg.add_child(limb.node(0.012, true))
		add_child(leg)
		_legs.append(leg)

		var arm := Node3D.new()
		arm.position = Vector3(side * 0.31 * wide, 1.45, 0)
		var limb2 := MeshBuilder.new()
		limb2.blob(Vector3(0, -0.15, 0), Vector3(0.072, 0.18, 0.075), skin, 0.0, 0, 2)
		limb2.blob(Vector3(0, -0.42, -0.02), Vector3(0.055, 0.18, 0.058), skin, 0.0, 0, 2)
		limb2.blob(Vector3(0, -0.61, -0.04), Vector3(0.052, 0.062, 0.058), skin.lightened(0.04), 0.0, 0, 2)
		arm.add_child(limb2.node(0.012, true))
		_torso.add_child(arm)
		_arms.append(arm)


## Shows a tool in the right hand; small things stay hidden in the fist.
func show_tool(id: String) -> void:
	if _tool:
		_tool.queue_free()
		_tool = null
	if id in Hands.LONG or id in ["crossbow", "pistol", "rock"]:
		_tool = ItemModels.node(id)
		_tool.position = Vector3(0, -0.62, -0.10)
		_tool.rotation = Vector3(-1.25, 0, 0)
		if id == "rock":
			_tool.scale = Vector3.ONE * 0.10
			_tool.position = Vector3(0, -0.70, -0.06)
		_arms[1].add_child(_tool)


func show_shield(on: bool) -> void:
	if _shield:
		_shield.queue_free()
		_shield = null
	if on:
		_shield = ItemModels.node("shield")
		_shield.position = Vector3(-0.10, -0.45, -0.12)
		_shield.rotation.y = 0.5
		_arms[0].add_child(_shield)


## Called every physics frame with the ground speed.
func animate(speed: float, grounded: bool, delta: float) -> void:
	_stride += speed * delta * 1.9
	var reach := clampf(speed / 6.0, 0.0, 1.0) * 0.75
	if not grounded:
		reach = 0.35
	var beat := sin(_stride)
	_legs[0].rotation.x = beat * reach
	_legs[1].rotation.x = -beat * reach
	_arms[0].rotation.x = -beat * reach * 0.8
	_swing = move_toward(_swing, 0.0, delta * 3.2)
	_arms[1].rotation.x = beat * reach * 0.6 + 0.35 + sin(_swing * PI) * 2.1
	position.y = absf(cos(_stride)) * reach * 0.05
	rotation.x = -reach * 0.08


func chop() -> void:
	_swing = 1.0
