extends StaticBody3D
## Harvestable node: tree, rock, ore or barrel. Hits, yields and tools come
## from the shared data/seed/resource_nodes.json.

enum Kind { TREE, ROCK, IRON, SULFUR, BARREL, HEMP, BERRY, HQM }

const DATA_PATHS := ["res://data/seed/resource_nodes.json", "res://data/island/resource_nodes.json"]
const TYPES := ["tree", "rock", "iron", "sulfur", "barrel", "hemp", "berry_bush", "hqm"]

static var _data: Dictionary = {}

@export var kind: Kind = Kind.TREE
## The look of a tree: "grass", "snow", "swamp" or "dry".
@export var biome := "grass"
@export var variant := 0

var hits_left := 3

@onready var mesh_root: Node3D = $MeshRoot
@onready var _shape: CollisionShape3D = $CollisionShape3D


static func definition(node_kind: int) -> Dictionary:
	if _data.is_empty():
		for entry in GameItems.read_rows(DATA_PATHS, "nodes"):
			_data[entry["nodeType"]] = entry
	return _data.get(TYPES[node_kind], {})


func _ready() -> void:
	hits_left = int(definition(kind).get("nodeHealth", 3))
	var box := BoxShape3D.new()
	match kind:
		Kind.TREE:
			mesh_root.add_child(GameModels.show(_tree_mesh(), 0.035))
			box.size = Vector3(0.8, 5.0, 0.8)
		Kind.BARREL:
			var paint: Color = [Color(0.75, 0.28, 0.20), Color(0.24, 0.44, 0.62), Color(0.80, 0.62, 0.22)][variant % 3]
			mesh_root.add_child(GameModels.show(GameModels.barrel(paint), 0.02))
			box.size = Vector3(0.8, 1.1, 0.8)
		Kind.HEMP, Kind.BERRY:
			mesh_root.add_child(GameModels.show(GameModels.hemp() if kind == Kind.HEMP else GameModels.berry_bush(), 0.02))
			box.size = Vector3(1.0, 1.3, 1.0)
		_:
			var ore := Color.TRANSPARENT
			if kind == Kind.IRON:
				ore = Color(0.80, 0.48, 0.30)
			elif kind == Kind.SULFUR:
				ore = Color(0.95, 0.85, 0.30)
			elif kind == Kind.HQM:
				ore = Color(0.55, 0.78, 0.88)
			mesh_root.add_child(GameModels.show(GameModels.rock(variant, ore), 0.03))
			box.size = Vector3(1.9, 1.5, 1.7)
	_shape.shape = box
	_shape.position = Vector3(0, box.size.y * 0.5 - 0.1, 0)


func _tree_mesh() -> ArrayMesh:
	match biome:
		"snow":
			return GameModels.pine(variant % 3, true)
		"swamp":
			return GameModels.dead_tree(variant % 3)
		"dry":
			return GameModels.dead_tree(variant % 3) if variant % 4 != 0 else GameModels.broadleaf(3)
	return GameModels.broadleaf(variant % 3) if variant % 3 == 0 else GameModels.pine(variant % 3)


## "Axe", "Pickaxe" or "": the tools that give more (see Weapons.TOOLS).
func tool_group() -> String:
	return definition(kind).get("requiredTool", "")


## The hardest ore does not even scratch under a stone tool.
func too_hard_for(power: int) -> bool:
	return power < int(definition(kind).get("needsPower", 1))


## What one hit gives. `power` multiplies the yield (see Weapons).
func drops(power: int = 1) -> Dictionary:
	if hits_left <= 0:
		return {}
	var def := definition(kind)
	var out := {def["resourceItemId"]: int(def["yieldPerHit"]) * power}
	if def.has("bonusResourceId"):
		out[def["bonusResourceId"]] = int(def["bonusYield"])
	return out


## One hit.
func gather(power: int = 1) -> Dictionary:
	var out := drops(power)
	if out.is_empty():
		return out
	hits_left -= 1
	if hits_left <= 0:
		_break_down()
	else:
		var tween := create_tween()
		tween.tween_property(mesh_root, "rotation:z", 0.05, 0.05)
		tween.tween_property(mesh_root, "rotation:z", -0.035, 0.08)
		tween.tween_property(mesh_root, "rotation:z", 0.0, 0.10)
	return out


## Trees fall over, everything else crumbles.
func _break_down() -> void:
	_shape.set_deferred("disabled", true)
	var tween := create_tween()
	if kind == Kind.TREE:
		tween.tween_property(mesh_root, "rotation:x", PI * 0.48, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_interval(0.5)
	tween.tween_property(mesh_root, "scale", Vector3.ONE * 0.01, 0.25)
	tween.tween_callback(queue_free)
