extends CharacterBody3D
## A living thing: deer, boar, wolf, bear, or the guard of a place. Numbers and
## loot come from scripts/core/animals.gd.
##
## Nothing attacks without a warning: a wolf howls, circles and keeps away from
## fire; a boar and a bear snort first; a guard calls out.

const Animals := preload("res://scripts/core/animals.gd")
const SIGHT := 75.0  # further away it stands still and costs nothing
const LAYER := 16

enum Mood { CALM, WARN, CIRCLE, ATTACK, FLEE, DEAD }

var type: int = Animals.Type.WOLF
var life: Animals.Animal
var mood := Mood.CALM
var home := Vector3.ZERO
var hits_left := 3  # of the body

var _def: Dictionary
var _legs: Array = []
var _model: Node3D
var _goal := Vector3.ZERO
var _wait := 0.0
var _mood_time := 0.0
var _cooldown := 0.0
var _stride := 0.0
var _lunge := 0.0
var _flash := 0.0
var _side := 1.0
var _dodge := 0.0
var _loot: Dictionary = {}

@onready var world: Node3D = get_tree().get_first_node_in_group("world")
@onready var player: Node3D = world.player


func _ready() -> void:
	add_to_group("creature")
	life = Animals.Animal.new(type)
	_def = life.get_def()
	collision_layer = LAYER
	collision_mask = 1
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.5
	home = global_position
	_goal = home
	_side = 1.0 if randf() < 0.5 else -1.0
	var shape := CollisionShape3D.new()
	if is_guard():
		_model = load("res://scripts/player/survivor.gd").new()
		add_child(_model)
		_model.dress(["hazmat"], "pistol")
		var tall := CapsuleShape3D.new()
		tall.radius = 0.35
		tall.height = 1.8
		shape.shape = tall
		shape.position.y = 0.9
	else:
		var made := AnimalModels.make(_def["id"])
		_model = made["root"]
		_legs = made["legs"]
		add_child(_model)
		var look: Dictionary = AnimalModels.LOOKS[_def["id"]]
		var round := CapsuleShape3D.new()
		round.radius = maxf(look["wide"] * 1.25, 0.3)
		round.height = look["high"] + look["wide"] * 1.6
		shape.shape = round
		shape.position.y = round.height * 0.5
	add_child(shape)
	for part: GeometryInstance3D in _model.find_children("*", "GeometryInstance3D", true, false):
		part.visibility_range_end = SIGHT
		if part in _legs:
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func is_guard() -> bool:
	return type == Animals.Type.SCIENTIST


func is_dead() -> bool:
	return mood == Mood.DEAD


func _physics_process(delta: float) -> void:
	if mood == Mood.DEAD:
		_wait -= delta
		if _wait <= 0.0:
			queue_free()
		return
	var away := global_position.distance_to(player.global_position)
	if away > SIGHT:
		return
	_mood_time += delta
	_cooldown -= delta
	_dodge -= delta
	_lunge = move_toward(_lunge, 0.0, delta * 3.0)
	_think(away, delta)
	if not is_on_floor():
		velocity.y -= 14.0 * delta
	move_and_slide()
	_animate(delta)
	if global_position.y < -20.0:
		queue_free()


# --- deciding ---

func _set_mood(to: Mood) -> void:
	if mood != to:
		mood = to
		_mood_time = 0.0


## How far it notices the player: crouching halves it, wolves hunt at night.
func _sense() -> float:
	var far: float = _def["agro_range"]
	if player.crouching:
		far *= 0.5
	if type == Animals.Type.WOLF and world.is_night():
		far *= 1.4
	return far


func _think(away: float, delta: float) -> void:
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var toward := to_player.normalized()
	match mood:
		Mood.CALM:
			_wander(delta)
			if away < _sense() and player.health > 0.0:
				if type == Animals.Type.DEER:
					_set_mood(Mood.FLEE)
				elif not is_guard() or _sees_player():
					_set_mood(Mood.WARN)
					_call_out()
		Mood.WARN:
			_face(toward, delta)
			_go(Vector3.ZERO, 0.0)
			if _mood_time > (1.4 if type != Animals.Type.BEAR else 1.8):
				_set_mood(Mood.CIRCLE if type == Animals.Type.WOLF else Mood.ATTACK)
		Mood.CIRCLE:
			var afraid: bool = player.has_fire()
			var ring := 11.0 if afraid else 6.5
			var along := toward.cross(Vector3.UP) * _side
			_go((along + toward * clampf((away - ring) * 0.5, -1.0, 1.0)).normalized(), _def["speed"] * 0.75)
			if afraid:
				if _mood_time > 10.0:
					_set_mood(Mood.FLEE)
			elif _mood_time > 3.0:
				_set_mood(Mood.ATTACK)
		Mood.ATTACK:
			if is_guard():
				_guard(away, toward, delta)
			else:
				_charge(away, toward, delta)
		Mood.FLEE:
			_go(-toward, _def["speed"])
			if _mood_time > 7.0 or away > 45.0:
				home = global_position
				_goal = home
				_set_mood(Mood.CALM)
	if mood in [Mood.CIRCLE, Mood.ATTACK] and away > _sense() * 2.2 + 6.0:
		_set_mood(Mood.CALM)


func _wander(delta: float) -> void:
	var way := _goal - global_position
	way.y = 0.0
	_wait -= delta
	if way.length() < 1.0 or _wait < -9.0:
		_go(Vector3.ZERO, 0.0)
		if _wait <= 0.0:
			var reach := 7.0 if is_guard() else 16.0
			_goal = home + Vector3(randf_range(-reach, reach), 0, randf_range(-reach, reach))
			_wait = randf_range(2.0, 7.0)
	else:
		_go(way.normalized(), _def["walk"])


func _charge(away: float, toward: Vector3, delta: float) -> void:
	if type == Animals.Type.WOLF and player.has_fire():
		_set_mood(Mood.CIRCLE)
		return
	if away > _def["attack_range"] * 0.75:
		_go(toward, _def["speed"])
	else:
		_go(Vector3.ZERO, 0.0)
		_face(toward, delta)
	if away < _def["attack_range"] and _cooldown <= 0.0 and absf(player.global_position.y - global_position.y) < 2.0 and _sees_player():
		_cooldown = _def["attack_cooldown"]
		_lunge = 1.0
		Sfx.play("bite", global_position)
		player.hurt(_def["damage"], randf() < _def.get("bleed", 0.0))


## Shoots from where it stands and does not leave its place.
func _guard(away: float, toward: Vector3, delta: float) -> void:
	_face(toward, delta)
	var sees := _sees_player()
	var far_from_home := global_position.distance_to(home) > 14.0
	_go(toward if away > 13.0 and not far_from_home and sees else Vector3.ZERO, _def["walk"])
	if not sees:
		if _mood_time > 9.0:
			_set_mood(Mood.CALM)
		return
	_mood_time = 0.0
	if _cooldown <= 0.0 and away < 28.0:
		_cooldown = randf_range(1.1, 1.8)
		var from := global_position + Vector3(0, 1.4, 0) + toward * 0.6
		var hit := randf() < clampf(0.85 - away * 0.025 - player.velocity.length() * 0.04, 0.15, 0.8)
		var to := player.global_position + Vector3(0, 1.1, 0) + (Vector3.ZERO if hit else Vector3(randf_range(-1, 1), randf_range(-0.4, 1), randf_range(-1, 1)))
		Fx.trail(world, from, to)
		Fx.flash(world, from, Color(1.0, 0.8, 0.4))
		Sfx.play("shot", from)
		if hit:
			player.hurt(_def["damage"], false)


func _sees_player() -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.0, 0), player.global_position + Vector3(0, 1.0, 0), 5)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _call_out() -> void:
	match type:
		Animals.Type.WOLF:
			Sfx.play("howl", global_position, 4.0)
			GameEvents.show_message("ذئب يعوي قربك! النار والشعلة تبعدانه")
		Animals.Type.BEAR:
			Sfx.play("growl", global_position, 4.0, 0.05)
			GameEvents.show_message("دب غاضب! ابتعد بهدوء")
		Animals.Type.BOAR:
			Sfx.play("snort", global_position)
		Animals.Type.SCIENTIST:
			Sfx.play("alert", global_position)
			GameEvents.show_message("حارس رآك! احتمِ خلف شيء")


# --- moving ---

func _go(way: Vector3, speed: float) -> void:
	if way == Vector3.ZERO:
		velocity.x = move_toward(velocity.x, 0.0, 0.6)
		velocity.z = move_toward(velocity.z, 0.0, 0.6)
		return
	if _dodge > 0.0:
		way = way.rotated(Vector3.UP, 1.2 * _side)
	elif is_on_wall():
		_dodge = randf_range(0.5, 1.0)
		_side = -_side if randf() < 0.3 else _side
	# Nobody walks into the sea.
	var next := global_position + way * 2.5
	if world.terrain.height_at(next.x, next.z) < 0.25:
		way = (Vector3.ZERO - global_position)
		way.y = 0.0
		way = way.normalized()
	velocity.x = way.x * speed
	velocity.z = way.z * speed
	_face(way, 1.0 / 60.0)


func _face(way: Vector3, delta: float) -> void:
	if way.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), minf(delta * 7.0, 1.0))


func _animate(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	_flash = maxf(0.0, _flash - delta)
	if is_guard():
		_model.animate(speed, true, delta)
		return
	_stride += speed * delta * 2.6
	var reach := clampf(speed / 5.0, 0.0, 1.0) * 0.7
	for i in 4:
		_legs[i].rotation.x = sin(_stride + (PI if i in [1, 2] else 0.0)) * reach
	_model.position = Vector3(0, absf(sin(_stride)) * reach * 0.06, -sin(_lunge * PI) * 0.6)
	_model.rotation.x = sin(_lunge * PI) * -0.25


# --- being hit ---

## Returns true when this hit killed it.
func hurt(amount: float) -> bool:
	if is_dead():
		return false
	life.take_damage(amount)
	Fx.burst(world, global_position + Vector3(0, 0.8, 0), Color(0.70, 0.16, 0.14), 7, 2.5)
	if life.is_dead():
		_die()
		return true
	Sfx.play("hurt_animal" if not is_guard() else "hurt", global_position)
	if type == Animals.Type.DEER or (type == Animals.Type.WOLF and life.health < life.max_health * 0.3):
		_set_mood(Mood.FLEE)
	elif mood != Mood.ATTACK:
		_set_mood(Mood.ATTACK)
	return false


func _die() -> void:
	mood = Mood.DEAD
	_wait = 120.0
	_loot = life.loot_once()
	velocity = Vector3.ZERO
	Sfx.play("fall", global_position)
	var tween := create_tween()
	tween.tween_property(_model, "rotation:z", PI * 0.48, 0.45).set_trans(Tween.TRANS_BOUNCE)
	tween.parallel().tween_property(_model, "position:y", 0.22, 0.45)
	GameEvents.show_message("اضرب الجسم لتأخذ الغنيمة")


# --- the body is gathered like a bush ---

func tool_kind() -> String:
	return "Hand"


func is_sweet(_at: Vector3) -> bool:
	return false


func move_mark(_at: Vector3) -> void:
	pass


func drops(_power := 1, _hits := 1) -> Dictionary:
	var out := {}
	if is_dead() and hits_left > 0:
		for id in _loot:
			var part := ceili(_loot[id] / float(hits_left))
			if part > 0:
				out[id] = part
	return out


func gather(_power := 1, _hits := 1) -> Dictionary:
	var out := drops()
	for id in out:
		_loot[id] -= out[id]
	hits_left -= 1
	if hits_left <= 0 or drops().is_empty():
		hits_left = 0
		queue_free()
	return out
