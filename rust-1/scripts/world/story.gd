class_name Story
extends Node
## The places of the story and who guards them: the wreck where it begins, the
## station with the cable, the mine with the generator, the radio tower, and
## the trader at his hut. Also hands every deed to the journal.

const TraderScript := preload("res://scripts/world/trader.gd")
const TowerScript := preload("res://scripts/world/radio_tower.gd")
const PartScript := preload("res://scripts/world/radio_part.gd")

const WRECK := Vector2(-12, 117)
const START := Vector2(-3, 108)
const MINE := Vector2(100, -18)
const MINE_TURN := 1.35  # the mouth looks at the road
const TOWER := Vector2(-2, -98)
const STATION_PART := Vector3(1.5, 0.35, 8.5)  # from the middle of the station
const TRADER := Vector2(-24.5, 42.0)
const GUARD_RANGE := 90.0
const GUARDS_BACK := 900.0

var journal := Journal.new()

var _guards: Array[Dictionary] = []  # {kind, pos, body, wait, part}

@onready var world: Node3D = get_parent()


func _ready() -> void:
	GameEvents.deed_done.connect(record)
	_place_wreck()
	_place_mine()
	var tower := TowerScript.new()
	tower.world = world
	tower.position = ground(TOWER)
	world.add_child(tower)
	var trader := TraderScript.new()
	trader.position = ground(TRADER)
	world.add_child(trader)
	var station: Vector2 = world.STATION
	_add_part("radio_cable", ground(station) + STATION_PART)
	_add_guard("raider", ground(station + Vector2(-6, 7)))
	_add_guard("raider", ground(station + Vector2(3, 11)))
	_add_guard("raider", ground(TOWER + Vector2(-6, 6)))
	_add_guard("raider", ground(TOWER + Vector2(7, 5)))
	_add_guard("brute", ground(TOWER + Vector2(1, 8)), "amplifier")
	for kind in Outposts.PLACES:
		for guard in Outposts.PLACES[kind]["guards"]:
			_add_guard(guard[0], world.outposts[kind].to_global(guard[1]))
	_add_guard("bear", mine_point(Vector3(0, 0.1, 7.5)))


func ground(at: Vector2) -> Vector3:
	return Vector3(at.x, world.terrain.height_at(at.x, at.y), at.y)


func mine_point(inside: Vector3) -> Vector3:
	return ground(MINE) + Basis(Vector3.UP, MINE_TURN) * inside


func _place_wreck() -> void:
	var at := ground(WRECK)
	_add_solid(LandmarkModels.wreck(), at + Vector3(0, -0.35, 0), 0.5, "Wreck")


func _place_mine() -> void:
	_add_solid(LandmarkModels.mine(), ground(MINE), MINE_TURN, "Mine")
	_add_solid(LandmarkModels.ore_cart(), mine_point(Vector3(0, 0, -1.9)), MINE_TURN, "OreCart")
	for z in [1.5, 8.0]:
		var lamp := OmniLight3D.new()
		lamp.position = mine_point(Vector3(1.2, 2.0, z))
		lamp.light_color = Color(1.0, 0.72, 0.38)
		lamp.light_energy = 1.1
		lamp.omni_range = 7.0
		world.add_child(lamp)
	_add_part("generator", mine_point(Vector3(0.9, 0.3, 9.2)))


func _add_solid(model: Node3D, at: Vector3, turn: float, node_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = at
	body.rotation.y = turn
	body.add_child(model)
	Solids.from_model(body, model)
	world.add_child(body)


# --- parts and guards ---

func _add_part(id: String, at: Vector3) -> void:
	var part := PartScript.new()
	part.item = id
	part.journal = journal
	part.position = at
	world.add_child(part)


func _add_guard(kind: String, at: Vector3, part := "") -> void:
	_guards.append({"kind": kind, "pos": at, "body": null, "wait": 0.0, "part": part})


func _process(delta: float) -> void:
	var here: Vector3 = world.player.global_position
	for guard in _guards:
		guard["wait"] = maxf(0.0, guard["wait"] - delta)
		if is_instance_valid(guard["body"]):
			if not guard["body"].dead and here.distance_to(guard["body"].global_position) > GUARD_RANGE + 25.0:
				guard["body"].queue_free()
				guard["body"] = null
		elif world.wildlife.enabled and guard["wait"] <= 0.0 and here.distance_to(guard["pos"]) < GUARD_RANGE:
			_wake(guard)


## The brute comes back only as long as his part is missing.
func _wake(guard: Dictionary) -> void:
	if guard["part"] in journal.parts:
		return
	var body: Creature = world.wildlife.spawn(guard["kind"], guard["pos"])
	body.set_meta("guard", true)
	body.died.connect(func(_c: Creature) -> void: guard["wait"] = GUARDS_BACK if guard["part"].is_empty() else 0.0)
	guard["body"] = body


# --- the journal ---

func record(deed: String, amount: int) -> void:
	for done in journal.record(deed, amount):
		Sound.play("goal")
		match done:
			"job":
				GameEvents.show_message(tr("أنجزت المهمة! عد إلى التاجر لتأخذ مكافأتك"))
			"later":
				var reward := journal.finish_later()
				give(reward)
				GameEvents.show_message(tr("أحسنت! المكافأة: %s") % Texts.cost(reward))
			"part":
				GameEvents.show_message(tr("وجدت قطعة من الراديو! (%d من %d)") % [journal.parts.size(), Journal.PARTS.size()])
	GameEvents.notify_goal(journal)


## A reward. What does not fit lies in a bag at the player's feet.
func give(reward: Dictionary) -> void:
	var rest := []
	for id in reward:
		var left: int = reward[id] - Inventory.add_up_to(id, reward[id])
		if left > 0:
			rest.append({"id": id, "count": left})
	if not rest.is_empty():
		world.add_structure("Bag", world.player.global_position, 0.0, {"items": rest})


## The tower calls for help: the game is won, but one can play on.
func win() -> void:
	journal.won = true
	GameEvents.notify_goal(journal)
	Sound.play("win")
	world.save_game()
	world.add_child(preload("res://scripts/ui/ending.gd").new())
