extends Node3D
## World pickup (Phase 5+). Shows a pack GLB model, bobs/spins,
## and is collected by walking close. Backpack raises capacity instead.

const ITEM_MODELS := {
	"food": "res://assets/models/pack/Can.glb",
	"water": "res://assets/models/pack/WaterBottle_1.glb",
	"bandage": "res://assets/models/pack/Bandages.glb",
	"medkit": "res://assets/models/pack/FirstAidKit.glb",
	"backpack": "res://assets/models/pack/Backpack.glb",
	"wood": "res://assets/models/pack/WoodLog.glb",
}

const COLLECT_RADIUS := 1.8
const BOB_SPEED := 2.0
const BOB_HEIGHT := 0.15
const SPIN_SPEED := 1.2
const MODEL_SIZE := 0.55  # the longest side, in metres

@export var item_id := "food"
@export var amount := 1
var wear := 0
## Just thrown away: not taken again until the player has walked off.
var waits := false
var _told := false

var _base_y := 0.0
var _time := 0.0
var _model_holder: Node3D

func _ready() -> void:
	_base_y = position.y
	_model_holder = Node3D.new()
	_model_holder.name = "ModelHolder"
	add_child(_model_holder)
	if ITEM_MODELS.has(item_id):
		var packed: PackedScene = load(ITEM_MODELS[item_id])
		if packed:
			var model: Node3D = packed.instantiate()
			_model_holder.add_child(model)
			_fit(model)
	else:
		var made := ItemModels.node(item_id)
		_model_holder.add_child(made)
		_fit(made)

## The pack models come in very different scales; bring them to one size.
func _fit(model: Node3D) -> void:
	var box := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := model.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	var longest := box.get_longest_axis_size()
	if longest <= 0.0:
		return
	var factor := MODEL_SIZE / longest
	model.scale *= factor
	model.position = Vector3(0, 0.45, 0) - box.get_center() * factor

func _process(delta: float) -> void:
	_time += delta
	_model_holder.position.y = BOB_HEIGHT * (0.5 + 0.5 * sin(_time * BOB_SPEED))
	_model_holder.rotation.y += SPIN_SPEED * delta
	_try_collect()

func _try_collect() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	if global_position.distance_to(player.global_position) > COLLECT_RADIUS:
		waits = false
		_told = false
		return
	if waits:
		return
	if item_id == "backpack":
		Inventory.grant_backpack()
		queue_free()
		return
	if Inventory.room_for(item_id) < amount:
		if not _told:
			_told = true
			GameEvents.show_message("الحقيبة ممتلئة!")
		return
	if Inventory.add(item_id, amount) if wear == 0 else Inventory.add_worn(item_id, wear):
		Sfx.play("pickup")
		GameEvents.show_message("أخذت: %s" % Texts.item(Inventory.resolve_id(item_id)))
		queue_free()
