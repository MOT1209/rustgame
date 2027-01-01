extends Node3D
## An arrow or a thrown spear in the air. It falls with the distance, and can
## be picked up where it lands.

var item := {"id": "arrow", "count": 1}
var velocity := Vector3.ZERO
var damage := 45.0

var _life := 6.0


func _ready() -> void:
	var model := ItemModels.node(item["id"])
	model.rotation.x = -PI * 0.5
	add_child(model)
	_turn()


func _turn() -> void:
	if velocity.length() > 0.1 and absf(velocity.normalized().y) < 0.99:
		look_at(global_position + velocity)


func _physics_process(delta: float) -> void:
	velocity.y -= 9.0 * delta
	var next := global_position + velocity * delta
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, next, 21))
	_life -= delta
	if hit.is_empty():
		global_position = next
		_turn()
		if _life <= 0.0 or next.y < -2.0:
			queue_free()
		return
	var body: Object = hit["collider"]
	if body.has_method("hurt") and not body.is_dead():
		GameEvents.notify_hit(body.hurt(damage))
		if item["id"] == "spear":
			_drop(hit["position"])
	else:
		Sfx.play("stick", hit["position"])
		_drop(hit["position"] + hit["normal"] * 0.1)
	queue_free()


func _drop(at: Vector3) -> void:
	var pickup: Node3D = load("res://scenes/world/pickup.tscn").instantiate()
	pickup.item_id = item["id"]
	pickup.wear = int(item.get("wear", 0))
	pickup.position = at
	get_parent().add_child(pickup)
