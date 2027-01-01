extends Fixture
## Hurts every creature that touches it, and wears out a little each time.

const DAMAGE := 12.0
const EVERY := 0.8
const WEAR := 5.0
const REACH := 0.7

var _wait := 0.0


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	var half: Vector3 = def["size"] * 0.5
	for creature: Creature in get_tree().get_nodes_in_group("creature"):
		var at := to_local(creature.global_position)
		if not creature.dead and absf(at.x) < half.x + REACH and absf(at.z) < half.z + REACH and absf(at.y) < 2.0:
			creature.take_hit(DAMAGE, global_position)
			take_damage(WEAR)
