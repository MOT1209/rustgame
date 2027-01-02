class_name Scenery
extends Node3D
## What is far away is drawn together: trees, rocks and houses beyond NEAR lose
## their ink line and their shadow and share one MultiMesh for each shape. It
## saves hundreds of draw calls, which is what a phone is slow at.

const NEAR := {"low": 36.0, "medium": 60.0, "high": 95.0}
const HOUSE_PART := 0.5  # a house has many pieces: only the closest half stays fine
const EDGE := 3.0  # walking to and fro at the border changes nothing
const CHECK := 0.2

## {node, mesh: MeshInstance3D or null, far: the shape that stands in for it,
## part: of the distance NEAR, hidden}
var _things: Array[Dictionary] = []
var _crowds: Dictionary = {}  # Mesh -> MultiMeshInstance3D
var _wait := 0.0


## mesh: what is drawn from afar instead; null = too small to be seen there.
func add(node: Node3D, mesh: MeshInstance3D = null, part := 1.0) -> void:
	_things.append({"node": node, "mesh": mesh, "far": null, "part": part, "hidden": false})
	_wait = 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = CHECK
		_sort(get_viewport().get_camera_3d())


func _sort(camera: Camera3D) -> void:
	if camera == null:
		return
	var eye := camera.global_position
	var near: float = NEAR[Settings.quality]
	var changed := {}
	var left: Array[Dictionary] = []
	for thing in _things:
		if not is_instance_valid(thing["node"]) or thing["node"].is_queued_for_deletion():
			_mark(changed, thing["far"])
			continue
		left.append(thing)
		var away := eye.distance_to(thing["node"].global_position)
		thing["hidden"] = away > near * thing["part"] - (EDGE if thing["hidden"] else 0.0)
		var mesh: MeshInstance3D = thing["mesh"]
		if mesh == null:
			thing["node"].visible = not thing["hidden"]
			continue
		mesh.visible = not thing["hidden"]
		var far: Mesh = mesh.mesh if thing["hidden"] else null
		if far != thing["far"]:
			_mark(changed, thing["far"])
			_mark(changed, far)
			thing["far"] = far
	_things = left
	for shape: Mesh in changed:
		_draw(shape)


static func _mark(changed: Dictionary, shape: Mesh) -> void:
	if shape != null:
		changed[shape] = true


func _draw(shape: Mesh) -> void:
	if not _crowds.has(shape):
		var crowd := MultiMeshInstance3D.new()
		crowd.multimesh = MultiMesh.new()
		crowd.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		crowd.multimesh.mesh = shape
		crowd.material_override = MeshBuilder.material(0.0)
		crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(crowd)
		_crowds[shape] = crowd
	var members := _things.filter(func(thing: Dictionary) -> bool: return thing["far"] == shape)
	var multi: MultiMesh = _crowds[shape].multimesh
	multi.instance_count = members.size()
	for i in members.size():
		multi.set_instance_transform(i, members[i]["mesh"].global_transform)
	_crowds[shape].visible = not members.is_empty()
