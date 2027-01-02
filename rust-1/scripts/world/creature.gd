class_name Creature
extends CharacterBody3D
## One animal or enemy in the world: body, health, hits and loot. What it wants
## to do next is decided by CreatureMind.

signal died(creature: Creature)

const LAYER := 8  # what weapons can hit, besides the world
const LOOT_LAYER := 4  # a dead one can be looked at, but no longer blocks
const CORPSE_TIME := 120.0
const STEP := 0.65
const FLASH_TIME := 0.10

static var _flash_material: StandardMaterial3D

var kind := ""
var def: Dictionary = {}
var health := 1.0
var dead := false
var loot: Dictionary = {}
var world: Node3D
var mind: CreatureMind

var _pose: CreaturePose
var _model: Node3D
var _push := Vector3.ZERO
var _flash := 0.0
var _mark: Label3D
var _corpse_left := CORPSE_TIME
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func setup(in_world: Node3D, id: String, model: Node3D) -> void:
	world = in_world
	kind = id
	def = Creatures.TYPES[id]
	health = def["health"]
	_model = model
	_model.rotation = Vector3.ZERO
	add_child(_model)
	_pose = CreaturePose.new(_model)
	mind = CreatureMind.new(self)


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = 1
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.5
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = def["size"]
	shape.shape = box
	shape.position.y = box.size.y * 0.5 + 0.02
	add_child(shape)
	_mark = Label3D.new()
	_mark.text = "!"
	_mark.font_size = 160
	_mark.outline_size = 40
	_mark.pixel_size = 0.004
	_mark.modulate = Color(1.0, 0.35, 0.2)
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.position.y = box.size.y + 0.55
	_mark.visible = false
	add_child(_mark)


func _physics_process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			_tint(null)
	if dead:
		_rot(delta)
		return
	var wish := mind.think(delta)  # where to, and how fast
	velocity.x = wish.x + _push.x
	velocity.z = wish.z + _push.z
	_push = _push.move_toward(Vector3.ZERO, delta * 22.0)
	if swimming():
		velocity.y = clampf((-0.45 - global_position.y) * 4.0, -2.0, 2.0)
	else:
		velocity.y = velocity.y - _gravity * delta if not is_on_floor() else 0.0
	_step_up(delta)
	move_and_slide()
	var flat := Vector2(wish.x, wish.z)
	if flat.length() > 0.2:
		face(global_position + wish, delta * 7.0)
	_mark.visible = mind.warning() > 0.0
	_pose.animate(flat.length(), mind.warning(), mind.grazing, delta)


func swimming() -> bool:
	return def.get("swims", false) and global_position.y < -0.4


func face(at: Vector3, weight := 1.0) -> void:
	var way := at - global_position
	if Vector2(way.x, way.z).length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), clampf(weight, 0.0, 1.0))


## Foundations and door sills are steps, not walls.
func _step_up(delta: float) -> void:
	var ahead := Vector3(velocity.x, 0, velocity.z) * delta
	if not is_on_floor() or ahead.length() < 0.001 or not test_move(global_transform, ahead):
		return
	var lifted := global_transform.translated(Vector3(0, STEP, 0))
	if not test_move(lifted, ahead + ahead.normalized() * 0.25):
		global_position += Vector3(0, STEP, 0) + ahead


# --- fighting ---

## The blow lands. `victim` is the player or something that was built.
func strike(victim: Node3D) -> void:
	_pose.strike()
	if def.get("shoots", false):
		var aim := victim.global_position + Vector3(0, 1.2, 0) if victim != null else to_global(Vector3(0.3, 1.4, -def["reach"]))
		Tracer.show_shot(world, to_global(Vector3(0.28, 1.35, -0.7)), aim)
		Sound.play_at("shot", global_position)
	else:
		Sound.play_at("swing", global_position)
	if victim == null:
		return
	if victim == world.player:
		world.player.combat.take_hit(def["damage"], global_position, def.get("bleed", 0.0))
	elif victim.has_method("take_damage"):
		victim.take_damage(def["damage"])


## Returns the damage that was dealt. Arrows bounce off an iron mask from the front.
func take_hit(amount: float, from: Vector3, by_arrow := false) -> float:
	if dead or amount <= 0.0:
		return 0.0
	var way := from - global_position
	way.y = 0.0
	if by_arrow and def.get("masked", false) and way.normalized().dot(-global_basis.z) > 0.35:
		Sound.play_at("clang", global_position)
		mind.provoke()
		return 0.0
	var dealt := minf(amount, health)
	health -= dealt
	_push = -way.normalized() * clampf(amount / maxf(def["health"], 30.0) * 9.0, 1.0, 6.0)
	_tint(_flash_overlay())
	_flash = FLASH_TIME
	if health <= 0.0:
		_die()
	else:
		Sound.play_at("hurt_person" if def.get("person", false) else "hurt_animal", global_position)
		mind.provoke()
	return dealt


static func _flash_overlay() -> StandardMaterial3D:
	if _flash_material == null:
		_flash_material = StandardMaterial3D.new()
		_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_material.albedo_color = Color(1.0, 0.92, 0.85, 0.8)
	return _flash_material


func _tint(material: Material) -> void:
	for part: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		part.material_overlay = material


# --- the end ---

func _die() -> void:
	dead = true
	loot = def["loot"].duplicate()
	collision_layer = LOOT_LAYER
	velocity = Vector3.ZERO
	_mark.visible = false
	_pose.fall()
	Sound.play_at("death_person" if def.get("person", false) else "death_animal", global_position)
	died.emit(self)
	GameEvents.notify_deed("kill:" + kind)


func _rot(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
		move_and_slide()
	_corpse_left -= delta
	if _corpse_left <= 0.0:
		queue_free()


## The text at the crosshair.
func prompt() -> String:
	return "خذ الغنيمة" if dead else ""


func interact() -> void:
	var gained: PackedStringArray = []
	for id in loot.keys():
		var got := Inventory.add_up_to(id, loot[id])
		loot[id] -= got
		if loot[id] <= 0:
			loot.erase(id)
		if got > 0:
			gained.append("+%d %s" % [got, Texts.item(id)])
	GameEvents.show_message("   ".join(gained) if not gained.is_empty() else "الحقيبة ممتلئة!")
	Sound.play("pickup")
	if loot.is_empty():
		collision_layer = 0
		_corpse_left = minf(_corpse_left, 1.5)
