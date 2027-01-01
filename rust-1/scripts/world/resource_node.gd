extends StaticBody3D
## Harvestable node: tree, rock, ore or barrel. Hits, yields and tools come
## from the shared data/seed/resource_nodes.json.

enum Kind { TREE, ROCK, IRON, SULFUR, BARREL, HEMP, BERRY }

const DATA_PATH := "res://data/seed/resource_nodes.json"
const TYPES := ["tree", "rock", "iron", "sulfur", "barrel", "hemp", "berry_bush"]
const TOOLS := {"Axe": "stone_hatchet", "Pickaxe": "stone_pickaxe"}
## What one bare-hand hit brings here. The prices came from the big game, so
## the amounts have to fit them too (the shared seed data brings a fifth).
const YIELD := {"tree": 50, "rock": 40, "iron": 25, "sulfur": 20, "hemp": 10, "berry_bush": 5, "barrel": 4}
const SWEET := 0.30  # how close to the mark a hit has to be

static var _data: Dictionary = {}

@export var kind: Kind = Kind.TREE
## The look of a tree: "grass", "snow", "swamp" or "dry".
@export var biome := "grass"
@export var variant := 0

var hits_left := 3

var _mark: Node3D

@onready var mesh_root: Node3D = $MeshRoot
@onready var _shape: CollisionShape3D = $CollisionShape3D


static func definition(node_kind: int) -> Dictionary:
	if _data.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary:
			for entry in parsed.get("nodes", []):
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
			mesh_root.add_child(GameModels.show(GameModels.rock(variant, ore), 0.03))
			box.size = Vector3(1.9, 1.5, 1.7)
	_shape.shape = box
	if kind != Kind.TREE:
		for part in mesh_root.get_children():
			part.visibility_range_end = 90.0  # small things far away cost time and show nothing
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


## The tool item that doubles the yield ("" = none).
func best_tool() -> String:
	return TOOLS.get(definition(kind).get("requiredTool", ""), "")


## "Axe", "Pickaxe", "Hand" or "Any".
func tool_kind() -> String:
	return definition(kind).get("requiredTool", "")


## What a hit gives. `power` multiplies the yield (2 or 3 with the right tool);
## on the mark one hit counts for two.
func drops(power: int = 1, hits: int = 1) -> Dictionary:
	if hits_left <= 0:
		return {}
	var def := definition(kind)
	hits = mini(hits, hits_left)
	var out := {def["resourceItemId"]: YIELD[TYPES[kind]] * power * hits}
	if def.has("bonusResourceId"):
		out[def["bonusResourceId"]] = int(def["bonusYield"])
	if kind == Kind.IRON and power >= 3 and hits_left <= hits:
		out["hqm"] = 2  # a metal pickaxe finds the good metal at the core
	return out


## Did the player hit the mark?
func is_sweet(at: Vector3) -> bool:
	return _mark != null and _mark.visible and at.distance_to(_mark.global_position) < SWEET


## Puts the mark somewhere else on the side that was hit.
func move_mark(at: Vector3) -> void:
	if kind > Kind.SULFUR or hits_left <= 0 or not at.is_finite():
		return
	if _mark == null:
		_mark = _make_mark(kind == Kind.TREE)
		add_child(_mark)
	var half: Vector3 = (_shape.shape as BoxShape3D).size * 0.5
	var p := _shape.global_transform.affine_inverse() * at
	var side := (p / half).abs().max_axis_index()
	var out := Vector3.ZERO
	out[side] = signf(p[side])
	for axis in 3:
		if axis != side:
			p[axis] = randf_range(-0.6, 0.6) * half[axis]
	if kind == Kind.TREE:
		p.y = randf_range(0.8, 1.7) / scale.y - half.y
	p[side] = half[side] * out[side]
	_mark.visible = true
	_mark.global_transform = Transform3D(Basis.looking_at(-(_shape.global_basis * out).normalized(),
			Vector3.UP if side != 1 else Vector3.RIGHT), _shape.global_transform * p + (_shape.global_basis * out).normalized() * 0.03)


static func _make_mark(cross: bool) -> Node3D:
	var b := MeshBuilder.new()
	var color := Color(0.90, 0.16, 0.12) if cross else Color(1.0, 0.92, 0.45)
	for turn in ([0.785, -0.785] if cross else [0.0, 1.57, 0.785, -0.785]):
		b.box(Vector3.ZERO, Vector3(0.30 if cross else 0.26, 0.055, 0.03), color, Basis(Vector3.BACK, turn))
	var node := MeshInstance3D.new()
	node.top_level = true
	node.mesh = b.build()
	node.material_override = MeshBuilder.material(0.0, color, 0.7)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## One hit.
func gather(power: int = 1, hits: int = 1) -> Dictionary:
	var out := drops(power, hits)
	if out.is_empty():
		return out
	hits_left = maxi(0, hits_left - hits)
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
	Sfx.play("fall" if kind == Kind.TREE else "break", global_position)
	if _mark:
		_mark.visible = false
	_shape.set_deferred("disabled", true)
	var tween := create_tween()
	if kind == Kind.TREE:
		tween.tween_property(mesh_root, "rotation:x", PI * 0.48, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_interval(0.5)
	tween.tween_property(mesh_root, "scale", Vector3.ONE * 0.01, 0.25)
	tween.tween_callback(queue_free)
