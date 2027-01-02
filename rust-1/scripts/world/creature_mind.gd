class_name CreatureMind
extends RefCounted
## Decides what a creature does: walk about, run away, hunt, warn, hit.
## think() is called every physics frame and returns the wished velocity.

enum Mood { WANDER, FLEE, HUNT, WARN, REST, LURK }

const LOOK_EVERY := 0.3
const FORGET := 6.0  # seconds without seeing the player
const FIRE_FEAR := 6.5
const LURK_AT := 9.5

var mood := Mood.WANDER
var grazing := false
var home := Vector3.ZERO
## A piece of the player's house that a raid goes for.
var raid_target: Node3D

var _body: Creature
var _def: Dictionary
var _goal := Vector3.ZERO
var _timer := 0.0  # of the mood
var _look := 0.0
var _unseen := 0.0
var _victim: Node3D
var _detour := 0.0
var _detour_side := 1.0
var _angry := false
var _leaving := false
var _rng := RandomNumberGenerator.new()


func _init(body: Creature) -> void:
	_body = body
	_def = body.def
	_rng.randomize()
	_look = _rng.randf() * LOOK_EVERY


func hunting() -> bool:
	return mood in [Mood.HUNT, Mood.WARN, Mood.REST]


## 0..1 while it is about to hit.
func warning() -> float:
	return 1.0 - clampf(_timer / _def["windup"], 0.0, 1.0) * 0.5 if mood == Mood.WARN else 0.0


## Something hurt it.
func provoke() -> void:
	_angry = true
	_unseen = 0.0
	if _def["mood"] == "shy":
		_start_fleeing()
	elif not hunting():
		_switch(Mood.HUNT)


## Morning: what came for the night goes away and disappears.
func leave() -> void:
	raid_target = null
	_leaving = true
	_start_fleeing()


## Goes for the player's house.
func raid(goal: Node3D) -> void:
	raid_target = goal
	_switch(Mood.WANDER)


func _switch(to: Mood, seconds := 0.0) -> void:
	mood = to
	_timer = seconds
	grazing = false


func think(delta: float) -> Vector3:
	_timer -= delta
	_look -= delta
	_unseen += delta
	_detour = maxf(0.0, _detour - delta)
	if _look <= 0.0 and not _leaving:
		_look = LOOK_EVERY
		_look_around()
	match mood:
		Mood.FLEE:
			if _timer <= 0.0:
				if _leaving:
					_body.queue_free()
				home = _body.global_position
				_switch(Mood.WANDER)
			return _walk(_goal, _def["run"])
		Mood.HUNT:
			return _hunt()
		Mood.WARN:
			if is_instance_valid(_victim):
				_body.face(_victim.global_position, delta * 6.0)
			if _timer <= 0.0:
				_body.strike(_victim if _can_reach(_victim, 1.2) else null)
				_switch(Mood.REST, _def["wait"])
			return Vector3.ZERO
		Mood.REST:
			if _timer <= 0.0:
				_switch(Mood.WANDER if is_instance_valid(raid_target) and _unseen > 1.0 else Mood.HUNT)
			return Vector3.ZERO
		Mood.LURK:
			return _lurk()
	return _wander()


# --- seeing ---

func _player() -> Node3D:
	return _body.world.player


func _flat_distance(at: Vector3) -> float:
	return Vector2(at.x - _body.global_position.x, at.z - _body.global_position.z).length()


func _look_around() -> void:
	var player := _player()
	var away := _flat_distance(player.global_position)
	var sees: float = _def["sees"] * (1.25 if player._is_sprinting else 1.0)
	var seen := away < sees and _clear_view(player)
	if seen:
		_unseen = 0.0
	if _def["mood"] == "shy":
		if seen and mood == Mood.WANDER:
			_start_fleeing()
		return
	if _def.get("fears_fire", false) and mood in [Mood.HUNT, Mood.LURK]:
		var by_fire: bool = _body.world.fire_near(player.global_position, FIRE_FEAR) != null
		if by_fire and mood == Mood.HUNT:
			_switch(Mood.LURK)
		elif not by_fire and mood == Mood.LURK:
			_switch(Mood.HUNT)
	if mood == Mood.WANDER and seen and (_def["mood"] == "wild" or _angry):
		Sound.play_at(_call_sound(), _body.global_position)
		_switch(Mood.HUNT)


func _call_sound() -> String:
	return {"wolf": "howl", "snow_wolf": "howl", "bear": "roar", "brute": "roar", "crocodile": "roar"}.get(_body.kind, "shout")


func _clear_view(player: Node3D) -> bool:
	var eyes: float = _def["size"].y * 0.8
	var query := PhysicsRayQueryParameters3D.create(_body.global_position + Vector3(0, eyes, 0),
			player.global_position + Vector3(0, 1.4, 0), 1)
	return _body.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _start_fleeing() -> void:
	var way := _body.global_position - _player().global_position
	way.y = 0.0
	way = way.normalized().rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6))
	_goal = _body.global_position + way * 30.0
	_switch(Mood.FLEE, _rng.randf_range(3.0, 5.0))


# --- moving ---

func _wander() -> Vector3:
	if is_instance_valid(raid_target):
		return _close_in(raid_target)
	if _timer <= 0.0:
		grazing = not grazing and _rng.randf() < 0.55
		_timer = _rng.randf_range(2.5, 6.0)
		var a := _rng.randf() * TAU
		_goal = home + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.0, 9.0)
	if grazing or _flat_distance(_goal) < 0.8:
		return Vector3.ZERO
	return _walk(_goal, _def["walk"])


func _hunt() -> Vector3:
	var player := _player()
	if _unseen > FORGET or player.global_position.y < -0.9 and not _def.get("swims", false):
		_angry = false
		home = _body.global_position
		_switch(Mood.WANDER)
		return Vector3.ZERO
	return _close_in(player)


## Walks up to the victim and, once it is near enough, gives the warning.
func _close_in(victim: Node3D) -> Vector3:
	if _can_reach(victim):
		_warn(victim)
		return Vector3.ZERO
	if _def.get("breaks", false) and _body.is_on_wall():
		for i in _body.get_slide_collision_count():
			var wall := _solid_of(_body.get_slide_collision(i).get_collider())
			if wall != null:
				_warn(wall)
				return Vector3.ZERO
	return _walk(victim.global_position, _def["run"])


func _warn(victim: Node3D) -> void:
	_victim = victim
	_switch(Mood.WARN, _def["windup"])
	Sound.play_at("shout" if _def.get("person", false) else "growl", _body.global_position)


## The built thing behind a collider, or null.
static func _solid_of(collider: Object) -> Node3D:
	if collider == null:
		return null
	var thing: Object = collider.get_meta("piece") if collider.has_meta("piece") else collider
	return thing as Node3D if thing.has_method("take_damage") and thing.has_meta("structure") else null


func _can_reach(victim: Node3D, stretch := 1.0) -> bool:
	if not is_instance_valid(victim):
		return false
	if _def.get("shoots", false) and victim == _player() and not _clear_view(victim):
		return false
	var reach: float = _def["reach"] * stretch
	if victim != _player():
		reach += 1.2  # a wall is wide, its middle is further away
	return _flat_distance(victim.global_position) < reach and absf(victim.global_position.y - _body.global_position.y) < 2.6


## Waits in the dark around the fire.
func _lurk() -> Vector3:
	var fire: Node3D = _body.world.fire_near(_player().global_position, FIRE_FEAR)
	if fire == null or _unseen > FORGET:
		_switch(Mood.WANDER)
		return Vector3.ZERO
	var out := _body.global_position - fire.global_position
	out.y = 0.0
	out = out.normalized().rotated(Vector3.UP, 0.35 * _detour_side)
	return _walk(fire.global_position + out * LURK_AT, _def["walk"] * 1.6)


## Straight towards a place, around what is in the way, never into the water.
func _walk(to: Vector3, speed: float) -> Vector3:
	var way := to - _body.global_position
	way.y = 0.0
	way = way.normalized()
	if _body.is_on_wall() and _detour <= 0.0:
		_detour = 0.9
		_detour_side = -_detour_side if _rng.randf() < 0.4 else _detour_side
	if _detour > 0.0:
		way = way.rotated(Vector3.UP, 1.15 * _detour_side)
	if not _def.get("swims", false):
		var ahead := _body.global_position + way * 1.6
		if _body.world.terrain.height_at(ahead.x, ahead.z) < 0.15 and _body.global_position.y < 1.5:
			_goal = home
			if mood == Mood.FLEE:
				way = -way
			else:
				return Vector3.ZERO
	return way * speed
