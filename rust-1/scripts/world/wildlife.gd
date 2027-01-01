extends Node3D
## Keeps the island alive: so many of each animal, each in its own land, and
## new ones some time after the old ones are gone. Never near the player.

const Creature := preload("res://scripts/world/creature.gd")
const Animals := preload("res://scripts/core/animals.gd")
const COMES_BACK := 260.0
## type -> how many, where they live
const HERDS := {
	Animals.Type.DEER: [8, ["grass", "dry"]],
	Animals.Type.BOAR: [5, ["swamp", "grass"]],
	Animals.Type.WOLF: [6, ["snow", "grass"]],
	Animals.Type.BEAR: [2, ["snow"]],
}

var enabled := true
var _rng := RandomNumberGenerator.new()
var _slots: Array = []  # [type, creature or null, seconds to wait]

@onready var world: Node3D = get_parent()


func _ready() -> void:
	_rng.randomize()
	for type in HERDS:
		for i in HERDS[type][0]:
			_slots.append([type, null, 0.0])


func clear() -> void:
	for slot in _slots:
		if is_instance_valid(slot[1]):
			slot[1].queue_free()
		slot[1] = null


func _process(delta: float) -> void:
	if not enabled:
		return
	for slot in _slots:
		if is_instance_valid(slot[1]):
			continue
		if slot[1] != null:
			slot[1] = null
			slot[2] = COMES_BACK
		slot[2] -= delta
		if slot[2] <= 0.0:
			var at := _place(HERDS[slot[0]][1])
			if at.is_finite():
				slot[1] = spawn(slot[0], at)
			else:
				slot[2] = 2.0
			return  # one at a time


func spawn(type: int, at: Vector3) -> Node3D:
	var node := Creature.new()
	node.type = type
	node.position = at
	add_child(node)
	return node


func _place(lands: Array) -> Vector3:
	for i in 12:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf_range(0.10, 1.0)) * 112.0
		var x := cos(a) * r
		var z := sin(a) * r
		var y: float = world.terrain.height_at(x, z)
		var at := Vector3(x, y + 0.3, z)
		if y > 0.8 and world.terrain.slope_at(x, z) < 0.6 and world.terrain.biome_at(x, z) in lands \
				and at.distance_to(world.player.global_position) > 42.0 and world._is_free(at):
			return at
	return Vector3.INF
