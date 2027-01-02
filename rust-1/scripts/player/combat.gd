extends Node
## The player's fighting: swinging, drawing a bow, and being hit.

const Arrow := preload("res://scripts/world/arrow.gd")
const AIM_HELP := 0.80  # cosine: a creature this close to the crosshair is hit
const ARROW_AIM := 60.0  # an arrow flies towards what is this close
const HIT_DELAY := 0.13  # the blow lands in the middle of the swing
const MUZZLE := Vector3(0.25, 1.5, -0.9)  # where the flash of a shot is
const ATTACK_MASK := 1 | 4 | Creature.LAYER

## Seconds the bow has been drawn; -1 = not drawing.
var drawn := -1.0

var _wait := 0.0
var _landing := 0.0
var _blow: Dictionary = {}
var _rng := RandomNumberGenerator.new()

@onready var player: CharacterBody3D = get_parent()


func _physics_process(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	if drawn >= 0.0:
		drawn += delta
		if player.input_locked or not Weapons.RANGED.has(player.hand()):
			drawn = -1.0
	if _landing > 0.0:
		_landing -= delta
		if _landing <= 0.0:
			_land_blow()


## The attack button goes down. True when the weapon in the hand shoots.
func pull() -> bool:
	var id: String = player.hand()
	if not Weapons.RANGED.has(id):
		return false
	var weapon: Dictionary = Weapons.RANGED[id]
	if not Inventory.has(weapon["ammo"]):
		GameEvents.show_message(tr("تحتاج %s") % Texts.item(weapon["ammo"]))
	elif _wait <= 0.0 and drawn < 0.0:
		drawn = 0.0
		if weapon["draw"] <= 0.0:
			release()
		else:
			Sound.play("bow_draw")
	return true


## How far the string is back, 0..1.
func pulled() -> float:
	return 0.0 if drawn < 0.0 else Weapons.draw_strength(drawn, Weapons.RANGED[player.hand()]["draw"])


## The attack button goes up: the arrow flies, or the shot falls.
func release() -> void:
	if drawn < 0.0:
		return
	var weapon: Dictionary = Weapons.RANGED.get(player.hand(), {})
	var strength := Weapons.draw_strength(drawn, weapon.get("draw", 0.0))
	drawn = -1.0
	if weapon.is_empty() or not Inventory.consume(weapon["ammo"]):
		return
	_wait = weapon["wait"]
	if weapon.get("instant", false):
		_shoot(weapon)
	else:
		_let_fly(weapon, strength)
	Inventory.use_up(player.belt_slot)


## From the eyes to what the crosshair is on. In third person the camera stands
## beside the head, so its own direction would miss.
func _aim(reach: float) -> Vector3:
	var camera: Camera3D = player.camera
	var eyes: Vector3 = player.camera_pivot.global_position
	var ahead: Vector3 = -camera.global_basis.z
	# Nothing between the camera and the player counts.
	var from: Vector3 = camera.global_position + ahead * maxf(0.0, (eyes - camera.global_position).dot(ahead))
	var query := PhysicsRayQueryParameters3D.create(from, from + ahead * reach, ATTACK_MASK)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	var way: Vector3 = hit.get("position", from + ahead * reach) - eyes
	return way.normalized() if way.length() > 1.0 else ahead


## A bullet: it hits at once whatever is in the crosshair.
func _shoot(weapon: Dictionary) -> void:
	var eyes: Vector3 = player.camera_pivot.global_position
	var to: Vector3 = eyes + _aim(weapon["reach"]) * weapon["reach"]
	var query := PhysicsRayQueryParameters3D.create(eyes, to, ATTACK_MASK)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	Tracer.show_shot(player.get_parent(), player.to_global(MUZZLE), hit.get("position", to))
	Sound.play("shot")
	player.shake(0.4)
	player.turn_view(Vector2(_rng.randf_range(-0.01, 0.01), -0.03))
	var target: Object = hit.get("collider")
	if target is Creature and not target.dead:
		report(target.take_hit(weapon["damage"], player.global_position), target)


func _let_fly(weapon: Dictionary, strength: float) -> void:
	var way := _aim(ARROW_AIM)
	var arrow := Arrow.new()
	arrow.velocity = way * weapon["speed"] * lerpf(0.5, 1.0, strength)
	arrow.damage = weapon["damage"] * strength
	arrow.ammo = weapon["ammo"]
	arrow.shooter = player
	arrow.position = player.camera_pivot.global_position + way * 0.5
	player.get_parent().add_child(arrow)
	Sound.play("bow_shoot")


## Swings at a creature in front of the player. False when there is none.
func swing() -> bool:
	var weapon := Weapons.melee(player.hand())
	var target := _creature_ahead(weapon["reach"])
	if target == null:
		return false
	if _landing > 0.0:
		return true
	_blow = {"target": target, "weapon": weapon, "slot": player.belt_slot}
	_landing = HIT_DELAY
	player._hit_wait = weapon["wait"]
	player.swing()
	Sound.play("swing")
	return true


func _land_blow() -> void:
	var target: Creature = _blow["target"] if is_instance_valid(_blow["target"]) else null
	var reach: float = _blow["weapon"]["reach"] + 0.6
	if target == null or target.dead or target.global_position.distance_to(player.global_position) > reach + 1.0:
		return
	report(target.take_hit(_blow["weapon"]["damage"], player.global_position), target)
	player.shake(0.25)
	if player.belt_slot == _blow["slot"]:
		Inventory.use_up(player.belt_slot)


## Tells the screen and the ears about a hit, by hand or by arrow.
func report(dealt: float, target: Creature) -> void:
	if dealt <= 0.0:
		return
	Sound.play("hit")
	GameEvents.notify_hit(target.def["name"], target.health / float(target.def["health"]))


func _creature_ahead(reach: float) -> Creature:
	var eyes: Vector3 = player.camera_pivot.global_position
	var look: Vector3 = -player.camera.global_basis.z
	var best: Creature = null
	var best_aim := AIM_HELP
	for creature: Creature in player.get_tree().get_nodes_in_group("creature"):
		if creature.dead:
			continue
		var size: Vector3 = creature.def["size"]
		var way := creature.global_position + Vector3(0, size.y * 0.5, 0) - eyes
		var away := way.length() - maxf(size.x, size.z) * 0.5
		if away > reach:
			continue
		# Right in front of the feet the direction means little.
		var aim := maxf(way.normalized().dot(look), 0.85 if away < 0.6 and way.dot(look) > 0.0 else -1.0)
		if aim > best_aim and _nothing_between(eyes, creature):
			best = creature
			best_aim = aim
	return best


func _nothing_between(eyes: Vector3, creature: Creature) -> bool:
	var middle := creature.global_position + Vector3(0, creature.def["size"].y * 0.6, 0)
	var query := PhysicsRayQueryParameters3D.create(eyes, middle, ATTACK_MASK)
	query.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit["collider"] is Creature


# --- being hit ---

func take_hit(amount: float, from: Vector3, bleed_chance := 0.0) -> void:
	amount *= Creatures.difficulty(player.get_parent().difficulty)["damage"]
	var blocked := _shield_up(from)
	if blocked:
		player.stamina -= Clothing.SHIELD_STAMINA
		Sound.play("clang")
	else:
		Sound.play("hurt")
		if _rng.randf() < bleed_chance:
			player.bleeding = 1.0
			GameEvents.show_message("أنت تنزف! استخدم ضمادًا")
	var left := Clothing.soften(amount, Inventory.worn["body"], blocked)
	GameEvents.notify_hurt(left)
	player.shake(0.6)
	player.take_damage(left)


## The shield is on the arm: it helps against what the player looks at, while
## nothing is being shot and there is breath left.
func _shield_up(from: Vector3) -> bool:
	if Inventory.worn["shield"].is_empty() or drawn >= 0.0 or player.stamina < Clothing.SHIELD_STAMINA:
		return false
	var way: Vector3 = from - player.global_position
	way.y = 0.0
	return way.normalized().dot(-player.global_basis.z) > 0.3
