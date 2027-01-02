extends Node3D
## Something to pick up: it bobs and spins, and is collected by walking close. Backpack raises capacity instead.

const COLLECT_RADIUS := 1.8
const BOB_SPEED := 2.0
const BOB_HEIGHT := 0.15
const SPIN_SPEED := 1.2
const MODEL_SIZE := 0.55  # the longest side, in metres

@export var item_id := "food"
@export var amount := 1

## A tool keeps its wear on the ground, and food its age (< 0 = fresh).
var wear := 0
var born := -1.0
## Just thrown away: not taken back until the player has walked off.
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
	var model := ItemModels.node(Inventory.resolve_id(item_id))
	_model_holder.add_child(model)
	_fit(model)

## The models come in very different scales; bring them to one size.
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
		Sound.play("pickup")
		Inventory.grant_backpack()
		queue_free()
		return
	var stack := {"id": item_id, "count": amount, "wear": wear}
	if born >= 0.0:
		stack["born"] = born
	var taken := Inventory.add_stack(stack)
	amount -= taken
	if amount <= 0:
		Sound.play("pickup")
		GameEvents.show_message(tr("أخذت: %s") % Texts.item(Inventory.resolve_id(item_id)))
		queue_free()
	elif not _told:
		_told = true  # once, not in every frame while standing on it
		GameEvents.show_message("الحقيبة ممتلئة!")
