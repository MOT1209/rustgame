extends Node3D
## An arrow or a bolt in the air. It falls a little, and what hits the ground
## can often be picked up again.

const PICKUP := preload("res://scenes/world/pickup.tscn")
const MASK := 1 | 4 | Creature.LAYER
const DROP := 7.0
const LIFE := 4.0
const SURVIVES := 0.6

var velocity := Vector3.ZERO
var damage := 0.0
var ammo := "arrow"
## Who shot it, and where from.
var shooter: Node3D

var _start := Vector3.ZERO
var _age := 0.0


func _ready() -> void:
	add_child(GearModels.arrow())
	_start = global_position
	look_at(global_position + velocity)


func _physics_process(delta: float) -> void:
	_age += delta
	velocity.y -= DROP * delta
	var to := global_position + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, to, MASK)
	query.exclude = [shooter.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		_land(hit)
		return
	global_position = to
	look_at(to + velocity)
	if _age > LIFE or to.y < -1.0:
		queue_free()


func _land(hit: Dictionary) -> void:
	var target: Object = hit["collider"]
	if target is Creature and not target.dead:
		shooter.combat.report(target.take_hit(damage, _start, true), target)
	else:
		Sound.play_at("arrow_land", hit["position"])
		if randf() < SURVIVES:
			var left := PICKUP.instantiate()
			left.item_id = ammo
			left.position = hit["position"]
			get_parent().add_child(left)
	queue_free()
