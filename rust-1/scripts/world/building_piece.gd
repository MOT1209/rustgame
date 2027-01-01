extends StaticBody3D
## One piece of a house in the world. Where it may stand is decided by
## BuildRules; this node shows it, blocks the way and swings the door.

const Items := preload("res://scripts/core/items.gd")

var entry: Dictionary = {}
var tier := "Twig"
var health := 10.0
var max_health := 10.0
var has_door := false
var is_open := false
## Seconds since it was built. A mistake can be taken back for free.
var age := 0.0
const FREE_TIME := 600.0
## Only the cupboard has one.
var storage: SlotInventory

var _mesh: MeshInstance3D
var _hinge: Node3D


func setup(slot: Dictionary, start_tier := "Twig") -> void:
	entry = slot
	tier = start_tier
	collision_layer = 5  # world + building: solid for the player
	collision_mask = 0
	transform = BuildRules.transform_of(slot)
	if slot["piece"] == "cupboard":
		storage = SlotInventory.new(12, Items.registry())


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.material_override = MeshBuilder.material(0.03)
	add_child(_mesh)
	if piece_id() in ["corner", "corner_floor"]:
		_add_corner(2.6 if piece_id() == "corner" else 0.20)
	else:
		for s in BuildingModels.shapes(piece_id()):
			_add_shape(self, s)
	set_tier(tier)


func _add_shape(body: Node3D, s: Array) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = s[1]
	shape.shape = box
	shape.transform = Transform3D(Basis(Vector3.RIGHT, s[2]), s[0])
	body.add_child(shape)


func _add_corner(thick: float) -> void:
	var points := PackedVector3Array()
	for p: Vector3 in BuildingModels.TRIANGLE:
		points.append_array([p, p - Vector3(0, thick, 0)])
	var shape := CollisionShape3D.new()
	shape.shape = ConvexPolygonShape3D.new()
	shape.shape.points = points
	add_child(shape)


func _process(delta: float) -> void:
	age += delta
	if age > FREE_TIME:
		set_process(false)


func is_fresh() -> bool:
	return age < FREE_TIME


func can_turn() -> bool:
	return piece_id() in ["stairs", "roof", "cupboard"]


func turn() -> void:
	entry["side"] = (entry["side"] + 1) % 4
	transform = BuildRules.transform_of(entry)


func piece_id() -> String:
	return entry["piece"]


func title() -> String:
	return "%s — %s" % [BuildRules.PIECES[piece_id()]["name"], Texts.TIERS.get(tier, tier)]


func set_tier(value: String, saved_health = null) -> void:
	tier = value
	max_health = BuildRules.max_health(tier)
	health = max_health if saved_health == null else clampf(float(saved_health), 1.0, max_health)
	if _mesh:
		_mesh.mesh = BuildingModels.mesh(piece_id(), tier)


func hang_door() -> void:
	if has_door:
		return
	has_door = true
	_hinge = Node3D.new()
	if piece_id() == "garage":
		_hang_shutter()
		return
	_hinge.position = Vector3(-0.58, 0, 0)
	add_child(_hinge)
	var leaf := StaticBody3D.new()
	leaf.collision_layer = 5
	leaf.collision_mask = 0
	leaf.set_meta("piece", self)
	leaf.add_child(GameModels.show(BuildingModels.door_leaf(), 0.02))
	_add_shape(leaf, [Vector3(0.58, 1.06, 0), Vector3(1.14, 2.08, 0.10), 0.0])
	_hinge.add_child(leaf)
	set_open(is_open, true)


## The garage door rolls up instead of swinging.
func _hang_shutter() -> void:
	add_child(_hinge)
	var leaf := StaticBody3D.new()
	leaf.collision_layer = 5
	leaf.collision_mask = 0
	leaf.set_meta("piece", self)
	leaf.add_child(GameModels.show(BuildingModels.garage_leaf(), 0.02))
	_add_shape(leaf, [Vector3(0, 1.25, 0), Vector3(2.48, 2.48, 0.12), 0.0])
	_hinge.add_child(leaf)
	set_open(is_open, true)


func set_open(open: bool, at_once := false) -> void:
	is_open = open
	if _hinge == null:
		return
	if piece_id() == "garage":
		var up := 2.25 if open else 0.0
		if at_once:
			_hinge.position.y = up
		else:
			create_tween().tween_property(_hinge, "position:y", up, 0.7)
		return
	var angle := 1.75 if open else 0.0
	if at_once:
		_hinge.rotation.y = angle
	else:
		create_tween().tween_property(_hinge, "rotation:y", angle, 0.25)


## The text at the crosshair ("" = nothing to interact with).
func prompt() -> String:
	if storage != null:
		return "فتح الخزانة"
	if piece_id() in ["door", "garage"]:
		if not has_door:
			return "تعليق باب خشبي" if piece_id() == "door" else "تعليق باب كراج"
		return "إغلاق الباب" if is_open else "فتح الباب"
	return ""


func interact() -> void:
	if storage != null:
		GameEvents.open_storage(self)
	elif piece_id() in ["door", "garage"]:
		if has_door:
			set_open(not is_open)
			Sfx.play("door", global_position)
		elif Inventory.consume(door_item()):
			hang_door()
			GameEvents.show_message("تم تعليق الباب")
		else:
			GameEvents.show_message("تحتاج %s. اضغط %s واصنعه" % ["بابًا خشبيًا" if piece_id() == "door" else "باب كراج", Controls.hint("craft_menu")])


func door_item() -> String:
	return "garage_door" if piece_id() == "garage" else "wooden_door"


func save_data() -> Dictionary:
	return {
		"age": minf(age, FREE_TIME),
		"piece": piece_id(), "cell": [entry["cell"].x, entry["cell"].y], "level": entry["level"],
		"side": entry["side"], "base": entry["base"], "tier": tier, "health": health,
		"door": has_door, "open": is_open, "items": storage.to_array() if storage else [],
	}
