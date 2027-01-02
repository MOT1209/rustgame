class_name Wildlife
extends Node
## Fills the island with animals, sends wolves at night and raiders to the
## house. Only what is near the player really exists; the rest is a list.

const NEAR := 75.0  # an animal appears when the player is this close
const FAR := 105.0  # and disappears when he is this far away again
const MOST := 14  # living ones at the same time
const COMES_BACK := 400.0  # seconds after it was killed
const CHECK := 0.5
const SAFE_CAMP := 24.0  # nothing wild lives this close to the start
const FIRE_LIGHT := 10.0
const RAID_TIME := 0.58  # of the day
const HOUSE := 4  # this many pieces make a house worth raiding

## kind -> [how many, where, closest to the middle of the island]
const POPULATION := {
	"rabbit": [12, "grass", 14.0], "chicken": [8, "grass", 14.0], "deer": [9, "grass", 26.0],
	"boar": [6, "grass", 36.0], "wolf": [5, "grass", 50.0], "snow_wolf": [6, "snow", 0.0],
	"bear": [2, "snow", 0.0], "crocodile": [5, "swamp", 0.0],
}

## Tests switch everything off.
var enabled := true

var _homes: Array[Dictionary] = []  # {kind, pos, wait, body}
var _check := 0.0
var _was_night := false
var _raided := false
var _rng := RandomNumberGenerator.new()

@onready var world: Node3D = get_parent()


func _ready() -> void:
	# Its own numbers: the trees of older saves must stay where they are.
	_rng.seed = world.world_seed + 77
	for kind in POPULATION:
		var entry: Array = POPULATION[kind]
		for i in entry[0]:
			_homes.append({"kind": kind, "pos": _home_in(entry[1], entry[2]), "wait": 0.0, "body": null})


func _home_in(biome: String, closest: float) -> Vector3:
	var at := Vector3.ZERO
	for attempt in 200:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * 115.0
		at = Vector3(cos(a) * r, 0, sin(a) * r)
		at.y = world.terrain.height_at(at.x, at.z)
		var low := 0.1 if biome == "swamp" else 1.6
		if r >= closest and world.terrain.biome_at(at.x, at.z) == biome and at.y > low \
				and not world._in_clearing(at.x, at.z, 0.0) and world.terrain.slope_at(at.x, at.z) < 0.7 and at.distance_to(world.player.global_position) > SAFE_CAMP:
			break
	return at


func _process(delta: float) -> void:
	if not enabled:
		return
	_check -= delta
	if _check > 0.0:
		return
	_check = CHECK
	_keep_homes()
	_watch_the_night()


# --- the animals of the island ---

func _keep_homes() -> void:
	var here: Vector3 = world.player.global_position
	for home in _homes:
		home["wait"] = maxf(0.0, home["wait"] - CHECK)
		var away := here.distance_to(home["pos"])
		if is_instance_valid(home["body"]):
			if away > FAR and home["body"].global_position.distance_to(here) > FAR:
				home["body"].queue_free()
				home["body"] = null
		elif home["wait"] <= 0.0 and away < NEAR and away > 22.0 and living() < MOST:
			home["body"] = spawn(home["kind"], home["pos"])
			home["body"].died.connect(func(_c: Creature) -> void: home["wait"] = COMES_BACK)


func living() -> int:
	return get_tree().get_nodes_in_group("creature").filter(func(c: Creature) -> bool: return not c.dead).size()


func spawn(kind: String, at: Vector3) -> Creature:
	var model := AnimalModels.make(kind) if not Creatures.TYPES[kind].get("person", false) else PeopleModels.make(kind)
	var creature := Creature.new()
	creature.setup(world, kind, model)
	creature.add_to_group("creature")
	creature.position = Vector3(at.x, maxf(at.y, world.terrain.height_at(at.x, at.z)) + 0.1, at.z)
	creature.rotation.y = randf() * TAU
	creature.mind.home = creature.position
	world.add_child(creature)
	return creature


## Removes everything that lives (for tests and after sleeping).
func clear() -> void:
	for creature: Creature in get_tree().get_nodes_in_group("creature"):
		if not creature.has_meta("guard"):
			creature.queue_free()


func danger_near(at: Vector3, reach: float) -> bool:
	return get_tree().get_nodes_in_group("creature").any(func(c: Creature) -> bool:
		return not c.dead and c.mind.hunting() and c.global_position.distance_to(at) < reach)


# --- the night ---

func _watch_the_night() -> void:
	var night: bool = world.is_night()
	if night and not _was_night:
		_raided = false
		_send("wolf", Creatures.night_pack(world.day, world.difficulty))
	elif not night and _was_night:
		_send_home()
	_was_night = night
	if night and not _raided and world._time_of_day > RAID_TIME:
		_raided = true
		_start_raid()


## They come out of the dark around the player, and already know where he is.
func _send(kind: String, count: int) -> Array[Creature]:
	var out: Array[Creature] = []
	for i in count:
		var at := _dark_spot(world.player.global_position)
		if at == Vector3.ZERO:
			continue
		var creature := spawn(kind, at)
		creature.set_meta("night", true)
		creature.mind.provoke()
		out.append(creature)
	return out


func _dark_spot(around: Vector3) -> Vector3:
	for attempt in 24:
		var a := randf() * TAU
		var at := around + Vector3(cos(a), 0, sin(a)) * randf_range(28.0, 42.0)
		at.y = world.terrain.height_at(at.x, at.z)
		if at.y > 0.8 and world.fire_near(at, FIRE_LIGHT) == null:
			return at
	return Vector3.ZERO


func _send_home() -> void:
	for creature: Creature in get_tree().get_nodes_in_group("creature"):
		if creature.has_meta("night") and not creature.dead:
			creature.mind.leave()


func _start_raid() -> void:
	var goal := _raid_goal()
	if goal == null:
		return
	GameEvents.show_message(tr("الغزاة يهاجمون بيتك!"))
	Sound.play("horn")
	var band := _send("raider", Creatures.raid_size(world.day, world.difficulty))
	if world.story.journal.won:  # who stays on the island meets their chief
		band += _send("brute", 1)
	for raider in band:
		raider.mind.raid(goal)


func raid_is_coming() -> bool:
	return not _raided and world._time_of_day < RAID_TIME and _raid_goal() != null


## Any piece of the house near the player; null = nobody attacks tonight.
func _raid_goal() -> Node3D:
	var house: Array = world.pieces()
	if house.size() < HOUSE or Creatures.raid_size(world.day, world.difficulty) == 0:
		return null
	house = house.filter(func(p: Node3D) -> bool:
		return p.global_position.distance_to(world.player.global_position) < NEAR)
	return null if house.is_empty() else house.pick_random()


# --- saving ---

## Who is out tonight, so that loading neither ends nor repeats an attack.
func save_night() -> Dictionary:
	if not _was_night:
		return {}
	var out := []
	for creature: Creature in get_tree().get_nodes_in_group("creature"):
		if creature.has_meta("night") and not creature.dead:
			var at := creature.global_position
			out.append({"kind": creature.kind, "health": creature.health, "at": [at.x, at.y, at.z]})
	return {"raided": _raided, "creatures": out}


## Call this when the house and the player are back.
func load_night(saved: Dictionary) -> void:
	if saved.is_empty() or not world.is_night():
		return
	_was_night = true
	_raided = saved.get("raided", false) == true
	var list = saved.get("creatures")
	for entry in list if list is Array else []:
		if not entry is Dictionary or not Creatures.TYPES.has(entry.get("kind")) or not entry.get("at") is Array or entry["at"].size() != 3:
			continue
		var creature := spawn(entry["kind"], Vector3(entry["at"][0], entry["at"][1], entry["at"][2]))
		creature.health = clampf(float(entry.get("health", creature.health)), 1.0, creature.health)
		creature.set_meta("night", true)
		creature.mind.provoke()
		if entry["kind"] in ["raider", "brute"]:
			creature.mind.raid(_raid_goal())
