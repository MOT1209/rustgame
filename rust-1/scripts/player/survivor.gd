extends Node3D
## The survivor's body (third person, portrait, guards). Built in code and
## animated in code: the limbs swing with the walking speed.

const SKINS := [Color(0.80, 0.56, 0.40), Color(0.93, 0.74, 0.58), Color(0.60, 0.39, 0.26), Color(0.36, 0.23, 0.16)]
const HAIRS := [Color(0.24, 0.15, 0.10), Color(0.08, 0.07, 0.08), Color(0.62, 0.42, 0.20), Color(0.55, 0.22, 0.12)]
const LEATHER := Color(0.45, 0.29, 0.18)
const FIRST_LOOK := {"woman": false, "skin": 0, "hair": 0, "beard": true}
const IN_HAND := ["stone_hatchet", "stone_pickaxe", "metal_hatchet", "metal_pickaxe", "hammer", "spear", "bow", "pistol", "machete", "torch"]

var look: Dictionary = FIRST_LOOK.duplicate()
var worn: Array = []

var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _torso: Node3D
var _tool: Node3D
var _tool_id := ""
var _stride := 0.0
var _swing := 0.0
var _flinch := 0.0
var _low := 0.0
var _flat := 0.0


func _ready() -> void:
	_build()


## A new body with this look, these clothes and this tool.
func dress(ids: Array, tool := "", new_look := {}) -> void:
	worn = ids.duplicate()
	look.merge(new_look, true)
	if not tool.is_empty():
		_tool_id = tool
	if is_inside_tree():
		_build()


static func read_look(data: Variant) -> Dictionary:
	var out := FIRST_LOOK.duplicate()
	if data is Dictionary:
		out["woman"] = data.get("woman", false) == true
		out["beard"] = data.get("beard", true) == true
		out["skin"] = clampi(int(data.get("skin", 0)), 0, SKINS.size() - 1)
		out["hair"] = clampi(int(data.get("hair", 0)), 0, HAIRS.size() - 1)
	return out


func _build() -> void:
	for part in _legs + _arms + ([_torso] if _torso else []):
		part.queue_free()
	_legs = []
	_arms = []
	_tool = null
	var skin: Color = SKINS[look["skin"]]
	var woman: bool = look["woman"]
	var wide := 0.86 if woman else 0.95
	_torso = Node3D.new()
	add_child(_torso)

	var body := MeshBuilder.new()
	body.blob(Vector3(0, 1.08, 0), Vector3(0.18 if woman else 0.195, 0.22, 0.13), skin, 0.0, 0, 2)
	body.blob(Vector3(0, 1.34, 0), Vector3(0.26 * wide, 0.22, 0.155), skin, 0.0, 0, 2)
	for x in [-0.25, 0.25]:
		body.blob(Vector3(x * wide, 1.45, 0), Vector3(0.10, 0.095, 0.10) * wide, skin, 0.0, 0, 2)
	if not woman:
		for x in [-0.10, 0.10]:
			body.blob(Vector3(x, 1.37, -0.09), Vector3(0.115, 0.085, 0.065), skin.lightened(0.05), 0.0, 0, 2)
	body.cone(Vector3(0, 1.48, 0), 0.070, 0.060, 0.14, 8, skin)
	_torso.add_child(body.node(0.012, true))

	var rags := MeshBuilder.new()
	rags.cone(Vector3(0, 0.76, 0), 0.25, 0.205, 0.24, 14, LEATHER, Basis.IDENTITY, 0.10)
	rags.cone(Vector3(0, 0.97, 0), 0.212, 0.212, 0.06, 12, LEATHER.darkened(0.35))
	rags.box(Vector3(0, 0.99, -0.21), Vector3(0.08, 0.07, 0.03), Color(0.82, 0.70, 0.35))
	if woman:
		rags.blob(Vector3(0, 1.35, -0.01), Vector3(0.238, 0.125, 0.185), LEATHER.lightened(0.1), 0.0, 0, 2)
		rags.cone(Vector3(0, 1.20, 0), 0.205, 0.215, 0.10, 12, LEATHER.lightened(0.1))
	elif _shown_slots().is_empty():
		for z in [-0.155, 0.155]:
			rags.box(Vector3(0.02, 1.27, z), Vector3(0.06, 0.62, 0.03), LEATHER, Basis(Vector3.BACK, 0.62))
	_torso.add_child(rags.node(0.012))

	var head := MeshBuilder.new()
	head.blob(Vector3(0, 1.72, 0), Vector3(0.108 if woman else 0.115, 0.145, 0.13), skin, 0.0, 0, 2)
	head.box(Vector3(0, 1.71, -0.135), Vector3(0.028, 0.050, 0.04), skin.lightened(0.05))
	_torso.add_child(head.node(0.012, true))
	_torso.add_child(_face().node(0.010))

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
		arm.position = Vector3(side * 0.305 * wide, 1.44, 0)
		arm.rotation.z = side * 0.08
		var thick := 0.84 if woman else 0.94
		var limb2 := MeshBuilder.new()
		limb2.blob(Vector3(0, -0.15, 0), Vector3(0.072 * thick, 0.18, 0.075 * thick), skin, 0.0, 0, 2)
		limb2.blob(Vector3(0, -0.42, -0.02), Vector3(0.055 * thick, 0.18, 0.058 * thick), skin, 0.0, 0, 2)
		limb2.blob(Vector3(0, -0.60, -0.03), Vector3(0.044, 0.052, 0.050), skin.lightened(0.04), 0.0, 0, 2)
		for i in 4:
			limb2.blob(Vector3(-0.030 + i * 0.020, -0.665, -0.055), Vector3(0.012, 0.030, 0.018), skin.lightened(0.06), 0.0, 0, 1)
		limb2.blob(Vector3(-side * 0.045, -0.62, -0.075), Vector3(0.014, 0.030, 0.018), skin.lightened(0.06), 0.0, 0, 1)
		arm.add_child(limb2.node(0.010, true))
		_torso.add_child(arm)
		_arms.append(arm)
	if not worn.is_empty():
		Clothes.put_on(_torso, _legs, _arms, worn)
	show_tool(_tool_id)


func _shown_slots() -> Array:
	return worn.filter(func(id: String) -> bool: return ClothingRules.ITEMS[id][0] in ["chest", "armor"])


func _face() -> MeshBuilder:
	var hair: Color = HAIRS[look["hair"]]
	var face := MeshBuilder.new()
	face.blob(Vector3(0, 1.80, 0.03), Vector3(0.128, 0.095, 0.135), hair, 0.10, 4, 1)
	if look["woman"]:
		face.blob(Vector3(0, 1.72, 0.085), Vector3(0.120, 0.150, 0.075), hair, 0.08, 5, 1)
		face.cone(Vector3(0, 1.42, 0.135), 0.030, 0.060, 0.30, 7, hair)
		face.cone(Vector3(0, 1.69, 0.130), 0.045, 0.045, 0.03, 7, LEATHER)
	elif look["beard"]:
		face.blob(Vector3(0, 1.63, -0.055), Vector3(0.095, 0.080, 0.090), hair, 0.10, 6, 1)
	for x in [-0.045, 0.045]:
		face.box(Vector3(x, 1.745, -0.122), Vector3(0.026, 0.030, 0.012), Color(0.08, 0.07, 0.08))
		face.box(Vector3(x, 1.775, -0.120), Vector3(0.050, 0.014, 0.020), hair)
	return face


## Shows a tool in the right hand; small things stay hidden in the fist.
func show_tool(id: String) -> void:
	_tool_id = id
	if _tool:
		_tool.queue_free()
		_tool = null
	if id in IN_HAND and _arms.size() == 2:
		_tool = ItemModels.node(id)
		if id in ["torch", "machete"]:
			var box := ItemIcons._bounds(_tool, Transform3D.IDENTITY)
			_tool.scale = Vector3.ONE * 0.6 / maxf(box.get_longest_axis_size(), 0.001)
		_tool.position = Vector3(0, -0.62, -0.10)
		_tool.rotation = Vector3(-1.25 if id != "pistol" else -1.5, 0, 0)
		_arms[1].add_child(_tool)


## Called every physics frame with the ground speed.
func animate(speed: float, grounded: bool, delta: float, crouched := false, swimming := false) -> void:
	_stride += (speed + (1.5 if swimming else 0.0)) * delta * 1.9
	var reach := clampf(speed / 6.0, 0.0, 1.0) * 0.75
	if not grounded and not swimming:
		reach = 0.35
	var beat := sin(_stride)
	_low = move_toward(_low, 1.0 if crouched else 0.0, delta * 6.0)
	_flat = move_toward(_flat, 1.0 if swimming else 0.0, delta * 4.0)
	_flinch = move_toward(_flinch, 0.0, delta * 4.0)
	_swing = move_toward(_swing, 0.0, delta * 3.2)
	_legs[0].rotation.x = beat * reach + _low * 0.95
	_legs[1].rotation.x = -beat * reach - _low * 0.75
	var ready := 0.0 if _tool == null else 0.35
	_arms[0].rotation.x = lerpf(-beat * reach * 0.8, 1.6 + beat * 1.2, _flat) + _low * 0.3
	_arms[1].rotation.x = lerpf(beat * reach * 0.6 + ready + sin(_swing * PI) * 2.1, 1.6 - beat * 1.2, _flat)
	_torso.position = Vector3(0, absf(cos(_stride)) * reach * 0.05 - _low * 0.10, 0)
	_torso.rotation.x = -reach * 0.12 - _low * 0.35 + _flinch * 0.3
	position.y = -_low * 0.28 + _flat * 0.55
	rotation.x = -_flat * 1.1


func chop() -> void:
	_swing = 1.0


func flinch() -> void:
	_flinch = 1.0
