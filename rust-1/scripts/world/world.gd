extends Node3D
## World root: fills the island with trees, stones, houses and loot, and runs
## the day/night cycle. Everything is placed from `world_seed`, so the same
## seed always gives the same world.

const RESOURCE_PROTOTYPE := preload("res://scenes/world/resource_node.tscn")
const PICKUP_PROTOTYPE := preload("res://scenes/world/pickup.tscn")
const ResourceNode := preload("res://scripts/world/resource_node.gd")
const WorldSave := preload("res://scripts/world/world_save.gd")
const GameMenu := preload("res://scripts/ui/game_menu.gd")
const TouchControls := preload("res://scripts/ui/touch_controls.gd")
const PauseMenu := preload("res://scripts/ui/pause_menu.gd")
const LoadingCover := preload("res://scripts/ui/loading_cover.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Config := preload("res://scripts/core/config.gd")

const FIRST_ISLAND := 2027
const LAND_RADIUS := 118.0
const TREE_COUNT := 210
const ROCK_COUNT := 46
const ORE_COUNT := 14  # of each ore
const HQM_COUNT := 10
const BARREL_COUNT := 26
const HEMP_COUNT := 30
const BERRY_COUNT := 24

const CABINS := [
	[Vector2(-30, 44), 2.5], [Vector2(38, -40), -0.75], [Vector2(-40, -26), 1.0],
]
const STATION := Vector2(53, 21)

# Loot scatter: item id -> count
const LOOT := {
	"food": 14,
	"water": 14,
	"bandage": 8,
	"medkit": 4,
	"backpack": 2,
}

const MORNING := 0.995  # just before sunrise, so the new day starts by itself
const LOOT_RESPAWN := 600.0  # seconds
const BLOCKED_RETRY := 1.0  # a blocked spot is not checked again every frame
const LostBag := preload("res://scripts/world/lost_bag.gd")
const MapScreen := preload("res://scripts/ui/map_screen.gd")
const BENCH_REACH := 5.0  # how close a workbench must be
const BuildingPiece := preload("res://scripts/world/building_piece.gd")
const CUPBOARD_RADIUS := 25.0

## Set by the main menu: load the saved game instead of starting a new one.
static var continue_saved := false
## The save and the difficulty chosen there ("" = the exported key).
static var chosen_key := ""
static var chosen_difficulty := "normal"
static var chosen_look: Dictionary = Looks.FIRST
## 0 = the exported seed, which every island had before 0.7.0.
static var chosen_seed := 0

@export var world_seed := FIRST_ISLAND
## Tests point this at their own file.
@export var save_key := Config.SAVE_KEY

var day := 1
var difficulty := "normal"
var menu: GameMenu
var weather: Weather
var wildlife: Wildlife
var story: Story
var look: Dictionary = Looks.FIRST
var outposts: Dictionary = {}  # kind -> Outpost
var rules := BuildRules.new()
## Harvested nodes and collected loot: number -> seconds until it is back.
var regrowing: Dictionary = {}
var loot_waiting: Dictionary = {}

var _node_spots: Array[Dictionary] = []
var _loot_spots: Array[Dictionary] = []
var _live_nodes: Dictionary = {}
var _live_loot: Dictionary = {}
var _autosave := Config.AUTOSAVE_INTERVAL
var _grass := Grass.new()
var scenery := Scenery.new()
var _light: SkyLight

## 0..1 (0.25 = noon, 0.5 = sunset). The day length and the start time are
## shared with the JS game.
var _time_of_day := Config.DAY_START_TIME / Config.DAY_LENGTH
var _rng := RandomNumberGenerator.new()

@onready var sun: DirectionalLight3D = $Sun
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var player: Node3D = $Player
@onready var terrain: Terrain = $Terrain


func _ready() -> void:
	if not chosen_key.is_empty():
		save_key = chosen_key
	difficulty = chosen_difficulty
	look = chosen_look
	if chosen_seed > 0:
		world_seed = chosen_seed
	var saved := SaveSystem.read(save_key) if continue_saved else {}
	continue_saved = false
	Inventory.reset()
	SlotInventory.clock = 0.0
	if not saved.is_empty():
		WorldSave.prepare(self, saved)
	terrain.build(Terrain.FIRST_SEED if world_seed == FIRST_ISLAND else world_seed)
	add_child(scenery)
	_rng.seed = world_seed
	_light = SkyLight.new(sun, world_env.environment)
	player.place_at(Vector3(Story.START.x, terrain.height_at(Story.START.x, Story.START.y) + 0.2, Story.START.y))
	_spawn_landmarks()
	_spawn_outposts()
	_spawn_resources()
	_spawn_loot()
	add_child(_grass)
	var bare: Array = CABINS.map(func(c: Array) -> Array: return [c[0], 4.6])
	_grass.plant(terrain, LAND_RADIUS, bare + [[Outposts.PLACES["depot"]["at"], 7.0], [Outposts.PLACES["lab"]["at"], 9.5], [STATION, 12.5], [Story.MINE, 9.0], [Story.TOWER, 5.0]], world_seed)
	weather = Weather.new()
	add_child(weather)
	wildlife = Wildlife.new()
	add_child(wildlife)
	story = Story.new()
	add_child(story)
	_spawn_plants()
	menu = GameMenu.new()
	add_child(menu)
	add_child(PauseMenu.new())
	add_child(TouchControls.new())
	add_child(MapScreen.new())
	if saved.is_empty():
		Inventory.add("rock")
		GameEvents.show_message(tr("تحطمت سفينتك. اجمع الخشب والحجر قبل أن يحل الليل!"))
	else:
		WorldSave.restore(self, saved)
		GameEvents.show_message(tr("أهلًا بعودتك! اليوم %d") % day)
	player.set_look(look)
	GameEvents.notify_goal(story.journal)
	_tick_day_night(0.0)
	GameEvents.notify_day(day)
	_fit_shadows()
	Settings.changed.connect(_fit_shadows)
	BrowserStore.on_leaving(save_game)
	var cover := LoadingCover.new()
	cover.frames = LoadingCover.UNTIL_READY
	add_child(cover)


func _exit_tree() -> void:
	BrowserStore.stop_listening()


# --- saving ---

func save_game() -> bool:
	_autosave = Config.AUTOSAVE_INTERVAL
	var ok := SaveSystem.write(WorldSave.capture(self), save_key)
	if not ok:
		GameEvents.show_message("تعذّر الحفظ!")
	return ok


## Closing the window, or leaving the app on a phone.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if is_node_ready():
			save_game()


# --- things on the ground ---

## A stack that lies on the ground until it is taken. These are saved.
## stack: {id, count} and, if it has them, wear and born.
func drop_item(stack: Dictionary, at: Vector3) -> Node3D:
	var thing: Node3D = PICKUP_PROTOTYPE.instantiate()
	thing.item_id = stack["id"]
	thing.amount = int(stack["count"])
	thing.wear = int(stack.get("wear", 0))
	thing.born = float(stack.get("born", -1.0))
	thing.position = at
	thing.add_to_group("dropped")
	add_child(thing)
	return thing


## Just in front of the player, or at his feet when a wall is there.
func spot_ahead() -> Vector3:
	var from: Vector3 = player.global_position + Vector3(0, 0.8, 0)
	var to: Vector3 = from - player.global_basis.z * 1.2
	var query := PhysicsRayQueryParameters3D.create(from, to, 5)
	query.exclude = [player.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		to = from
	return Vector3(to.x, maxf(player.global_position.y, maxf(terrain.height_at(to.x, to.z), 0.0)), to.z)


# --- things the player builds ---

## saved: what save_data() of this thing returned earlier.
func add_structure(kind: String, pos: Vector3, turn: float, saved := {}) -> Node3D:
	var node: Node3D
	if kind == "Bag":
		node = LostBag.new()
	else:
		var item := Fixtures.item_of(kind)
		if item.is_empty():
			return null
		var script: Script = load(Fixtures.ALL[item].get("script", "res://scripts/world/fixture.gd"))
		node = script.new()
		node.setup(item, self)
	node.set_meta("structure", kind)
	node.position = pos
	node.rotation.y = turn
	add_child(node)
	if not saved.is_empty():
		node.load_data(saved)
	return node


## A burning fire within `reach` metres, or null.
func fire_near(at: Vector3, reach: float) -> Node3D:
	for fire: Node3D in get_tree().get_nodes_in_group("bonfire"):
		if fire.global_position.distance_to(at) < reach:
			return fire
	return null


## True when this bench ("Workbench", "Anvil") stands close to the player.
func has_bench(kind: String) -> bool:
	return structures().any(func(n: Node3D) -> bool:
		return n.get_meta("structure") == kind and n.position.distance_to(player.global_position) < BENCH_REACH)


## A house piece in a slot of the building grid.
func add_piece(entry: Dictionary, tier := "Twig", saved := {}) -> Node3D:
	rules.add(entry)
	var piece := BuildingPiece.new()
	piece.setup(entry, tier)
	piece.world = self
	piece.set_meta("structure", "Piece")
	add_child(piece)
	scenery.add(piece, piece.body_mesh, Scenery.HOUSE_PART)
	if saved.has("health"):
		piece.set_tier(tier, saved["health"])
	if saved.get("open", false) == true:
		piece.is_open = true
	if saved.get("door", false) == true:
		piece.hang_door()
	if piece.storage and saved.get("items") is Array:
		piece.storage.load_array(saved["items"])
	if entry["piece"] == "foundation":
		_grass.clear_at(piece.position)
	return piece


func pieces() -> Array:
	return structures().filter(func(n: Node) -> bool: return n.get_meta("structure") == "Piece")


## Takes a piece away, and everything that stood on it.
func remove_piece(piece: Node3D) -> void:
	rules.remove(piece.entry["key"])
	var gone := rules.collapse()
	piece.queue_free()
	for other in pieces():
		if other.entry["key"] in gone:
			_drop_storage(other)
			other.queue_free()
	_settle()
	if not gone.is_empty():
		GameEvents.show_message(tr("انهارت %d قطع كانت فوقها") % gone.size())


## Broken by an enemy or by decay: what was inside is not lost.
func break_piece(piece: Node3D) -> void:
	_drop_storage(piece)
	remove_piece(piece)


## Boxes, fires and tents fall when the floor under them is gone.
func _settle() -> void:
	var gone: Array[RID] = []
	for node in get_children():
		if node is CollisionObject3D and node.is_queued_for_deletion():
			gone.append(node.get_rid())
			for leaf: CollisionObject3D in node.find_children("*", "CollisionObject3D", true, false):
				gone.append(leaf.get_rid())
	for node: Node3D in structures():
		if node.get_meta("structure") == "Piece":
			continue
		var from := node.position + Vector3(0, 0.2, 0)
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 60.0, 5)
		query.exclude = gone + [node.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit["position"].y < node.position.y - 0.05:
			node.position.y = hit["position"].y


## What a broken cupboard held waits in a bag on the spot.
func _drop_storage(piece: Node) -> void:
	if piece.storage != null and not piece.storage.items.is_empty():
		add_structure("Bag", piece.position, piece.rotation.y, {"items": piece.storage.to_array()})


## Where a lost bag may lie: never behind a locked door.
func reachable(at: Vector3) -> Vector3:
	for place: Outpost in outposts.values():
		at = place.reachable(at)
	return at


func has_bed_near(at: Vector3) -> bool:
	return structures().any(func(n: Node3D) -> bool:
		return n.get_meta("structure") == "Bed" and n.global_position.distance_to(at) < 2.5)


## Why no foundation can stand in this cell ("" = free).
func blocked_reason(cell: Vector2i) -> String:
	var at := Vector2(cell) * BuildRules.CELL
	var reason := reserved_reason(at)
	if not reason.is_empty():
		return reason
	for node: Node3D in _live_nodes.values():
		if is_instance_valid(node) and absf(node.position.x - at.x) < 2.3 and absf(node.position.z - at.y) < 2.3:
			return "أزل ما يسد المكان أولًا"
	if _something_stands(at):
		return "أزل ما يسد المكان أولًا"
	return ""


## Is something standing on the ground of this cell? A fence along its edge is not.
func _something_stands(at: Vector2) -> bool:
	var low := INF
	var high := -INF
	for x in [-1.5, 0.0, 1.5]:
		for z in [-1.5, 0.0, 1.5]:
			var h := terrain.height_at(at.x + x, at.y + z)
			low = minf(low, h)
			high = maxf(high, h)
	var box := BoxShape3D.new()
	box.size = Vector3(2.5, high - low + 1.0, 2.5)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis(), Vector3(at.x, (low + high) * 0.5 + 0.5, at.y))
	query.collision_mask = 4  # what was built or lost; not the ground
	return get_world_3d().direct_space_state.intersect_shape(query).any(func(hit: Dictionary) -> bool:
		return not hit["collider"].has_meta("piece"))


## The road and the places of the island, where nothing is built.
func reserved_reason(at: Vector2) -> String:
	if absf(Terrain.road_offset(at.x, at.y)) < 5.6:
		return "لا يمكن البناء على الشارع"
	if at.distance_to(STATION) < 14.0:
		return "المكان محجوز"
	for cabin in CABINS:
		if at.distance_to(cabin[0]) < 7.0:
			return "المكان محجوز"
	for kind in Outposts.PLACES:
		if at.distance_to(Outposts.PLACES[kind]["at"]) < 14.0:
			return "المكان محجوز"
	if at.distance_to(Story.MINE) < 14.0 or at.distance_to(Story.TOWER) < 10.0:
		return "المكان محجوز"
	return ""


# --- upkeep ---

## Pieces near a cupboard, and what they need every day.
func pieces_near(cupboard: Node3D) -> Array:
	return pieces().filter(func(p: Node3D) -> bool: return p.position.distance_to(cupboard.position) <= CUPBOARD_RADIUS)


func upkeep_of(cupboard: Node3D) -> Dictionary:
	return BuildRules.upkeep(pieces_near(cupboard).map(func(p: Node) -> String: return p.tier))


## Every sunrise: a stocked cupboard pays for its house, the rest decays.
func _daily_upkeep() -> void:
	var safe := {}
	for cupboard in pieces():
		if cupboard.storage == null:
			continue
		var need := upkeep_of(cupboard)
		var can_pay := true
		for item in need:
			can_pay = can_pay and cupboard.storage.has(item, need[item])
		if not can_pay:
			continue
		for item in need:
			cupboard.storage.consume(item, need[item])
		for piece in pieces_near(cupboard):
			safe[piece] = true
	var weak := pieces().filter(func(p: Node) -> bool: return not safe.has(p))
	for piece in weak:
		if not is_instance_valid(piece) or piece.is_queued_for_deletion():
			continue
		piece.health -= piece.max_health * BuildRules.DECAY_PER_DAY
		if piece.health < 1.0:
			break_piece(piece)
	if not weak.is_empty():
		GameEvents.show_message("بيتك يتآكل! ضع مواد في خزانة الحماية")


func structures() -> Array:
	return get_children().filter(func(n: Node) -> bool:
		return n.has_meta("structure") and not n.is_queued_for_deletion())


# --- growing back ---

func _grow_back(delta: float) -> void:
	for id in _live_nodes.keys():
		if not is_instance_valid(_live_nodes[id]) or _live_nodes[id].hits_left <= 0:
			_live_nodes.erase(id)
			regrowing[id] = _node_spots[id]["wait"]
	for id in _live_loot.keys():
		if not is_instance_valid(_live_loot[id]) or _live_loot[id].is_queued_for_deletion():
			_live_loot.erase(id)
			loot_waiting[id] = LOOT_RESPAWN
	_count_down(regrowing, _node_spots, delta, _place_node)
	_count_down(loot_waiting, _loot_spots, delta, _place_loot)


func _count_down(waiting: Dictionary, spots: Array[Dictionary], delta: float, place: Callable) -> void:
	for id in waiting.keys():
		waiting[id] -= delta
		if waiting[id] > 0.0:
			continue
		if id >= spots.size():
			waiting.erase(id)
		elif _is_free(spots[id]["pos"]):
			waiting.erase(id)
			place.call(id)
		else:
			waiting[id] = BLOCKED_RETRY


## Nothing grows into the player or into his house.
func _is_free(pos: Vector3) -> bool:
	if player.global_position.distance_to(pos) < 6.0:
		return false
	for node: Node3D in structures():
		if node.position.distance_to(pos) < 4.5:
			return false
	return true

func _process(delta: float) -> void:
	_tick_day_night(delta)
	Inventory.age(delta)
	_grow_back(delta)
	_autosave -= delta
	if _autosave <= 0.0:
		save_game()


# --- placing things ---

## A free spot on dry land. `slope` is the steepest ground allowed.
func _spot(slope := 0.45, margin := 3.0, reach := LAND_RADIUS) -> Vector3:
	for attempt in 60:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * reach
		var x := cos(a) * r
		var z := sin(a) * r
		var y := terrain.height_at(x, z)
		if y < 1.5 and terrain.biome_at(x, z) != "swamp" or y < 0.35:
			continue
		if absf(Terrain.road_offset(x, z)) < 4.5 + margin or terrain.slope_at(x, z) > slope:
			continue
		if not _in_clearing(x, z, margin):
			return Vector3(x, y, z)
	return Vector3(12, terrain.height_at(12, 0), 0)


func _in_clearing(x: float, z: float, margin: float) -> bool:
	for center: Vector2 in Terrain.CLEARINGS:
		if Vector2(x, z).distance_to(center) < Terrain.CLEARINGS[center] * 0.75 + margin:
			return true
	# No trees at the wreck, so the first thing one sees is the island.
	return minf(Vector2(x, z).distance_to(Story.START), Vector2(x, z).distance_to(Story.WRECK)) < 8.0 + margin


## A spot beside the ring road.
func _roadside() -> Vector3:
	var a := _rng.randf() * TAU
	var side := 5.2 if _rng.randf() < 0.5 else -5.2
	var r := Terrain.ROAD_RADIUS + Terrain.ROAD_WOBBLE * sin(a * 3.0) + side
	var x := cos(a) * r
	var z := sin(a) * r
	return Vector3(x, terrain.height_at(x, z), z)


## High in the snow, where the strong metal is.
func _mountain_spot() -> Vector3:
	for attempt in 40:
		var spot := _spot(1.1, 1.5)
		if terrain.biome_at(spot.x, spot.z) == "snow" and spot.y > 5.0:
			return spot
	return _spot(0.7, 1.5)


func _add_solid(mesh: Mesh, pos: Vector3, turn: float, node_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation.y = turn
	body.add_child(GameModels.show(mesh, 0.03))
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)


func _spawn_landmarks() -> void:
	for entry in CABINS:
		var at: Vector2 = entry[0]
		_add_solid(GameModels.cabin(), Vector3(at.x, terrain.height_at(at.x, at.y) + 0.1, at.y), entry[1], "Cabin")
	# The station faces the road.
	_add_solid(GameModels.petrol_station(),
			Vector3(STATION.x, terrain.height_at(STATION.x, STATION.y), STATION.y), 1.19, "PetrolStation")


func _spawn_outposts() -> void:
	for kind in Outposts.PLACES:
		var place := Outpost.new()
		place.setup(kind, self)
		add_child(place)
		outposts[kind] = place


func is_radioactive(at: Vector3) -> bool:
	return outposts["lab"].is_radioactive(at)


func _add_resource(kind: int, pos: Vector3, size: float) -> void:
	_node_spots.append({
		"kind": kind, "variant": _rng.randi_range(0, 11), "pos": pos - Vector3(0, 0.05, 0),
		"turn": _rng.randf() * TAU, "size": size,
		"wait": float(ResourceNode.definition(kind).get("respawnTimeSeconds", 150)),
	})
	var id := _node_spots.size() - 1
	if not regrowing.has(id):
		_place_node(id)


func _place_node(id: int) -> void:
	var spot := _node_spots[id]
	var node: Node3D = RESOURCE_PROTOTYPE.instantiate()
	node.kind = spot["kind"]
	node.variant = spot["variant"]
	node.biome = terrain.biome_at(spot["pos"].x, spot["pos"].z)
	node.position = spot["pos"]
	node.rotation.y = spot["turn"]
	node.scale = Vector3.ONE * spot["size"]
	add_child(node)
	scenery.add(node, node.mesh_root.get_child(0))
	_live_nodes[id] = node


func _spawn_resources() -> void:
	for i in TREE_COUNT:
		_add_resource(ResourceNode.Kind.TREE, _spot(), _rng.randf_range(0.85, 1.35))
	for i in ROCK_COUNT:
		_add_resource(ResourceNode.Kind.ROCK, _spot(0.7, 1.5), _rng.randf_range(0.7, 1.35))
	for i in ORE_COUNT:
		_add_resource(ResourceNode.Kind.IRON, _spot(0.7, 1.5), _rng.randf_range(0.8, 1.1))
		_add_resource(ResourceNode.Kind.SULFUR, _spot(0.7, 1.5), _rng.randf_range(0.8, 1.1))
	for i in BARREL_COUNT:
		_add_resource(ResourceNode.Kind.BARREL, _roadside(), 1.0)


## Hemp and berries come last, so the numbers of the older nodes in a saved
## game stay the same.
func _spawn_plants() -> void:
	for i in HEMP_COUNT:
		_add_resource(ResourceNode.Kind.HEMP, _spot(0.5, 1.0), _rng.randf_range(0.9, 1.3))
	for i in BERRY_COUNT:
		_add_resource(ResourceNode.Kind.BERRY, _spot(0.5, 1.0), _rng.randf_range(0.9, 1.2))
	for i in HQM_COUNT:
		_add_resource(ResourceNode.Kind.HQM, _mountain_spot(), _rng.randf_range(0.8, 1.1))
	for z in [3.0, 6.0]:  # two are in the mine
		_add_resource(ResourceNode.Kind.HQM, story.mine_point(Vector3(-1.5, 0, z)), 0.55)


func _spawn_loot() -> void:
	for item_id in LOOT:
		for i in LOOT[item_id]:
			_loot_spots.append({"item": item_id, "pos": (_roadside() if i % 2 == 0 else _spot()) + Vector3(0, 0.1, 0)})
			var id := _loot_spots.size() - 1
			if not loot_waiting.has(id):
				_place_loot(id)


func _place_loot(id: int) -> void:
	var pickup: Node3D = PICKUP_PROTOTYPE.instantiate()
	pickup.item_id = _loot_spots[id]["item"]
	pickup.position = _loot_spots[id]["pos"]
	add_child(pickup)
	scenery.add(pickup)
	_live_loot[id] = pickup


# --- day and night ---

## The shadows are half of all drawing: a phone gets one near layer, not four.
func _fit_shadows() -> void:
	sun.directional_shadow_mode = {"low": DirectionalLight3D.SHADOW_ORTHOGONAL,
			"medium": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "high": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS}[Settings.quality]
	sun.directional_shadow_max_distance = {"low": 32.0, "medium": 60.0, "high": 90.0}[Settings.quality]


## The cold part of the night — the same window as DayNight.isNight in the JS game.
func is_night() -> bool:
	return _time_of_day > 0.5 and _time_of_day < 0.9


func _tick_day_night(delta: float) -> void:
	_time_of_day += delta / Config.DAY_LENGTH
	if _time_of_day >= 1.0:
		_time_of_day -= 1.0
		day += 1
		GameEvents.notify_deed("survive:night")
		GameEvents.notify_day(day)
		_daily_upkeep()
	var day_light := _light.paint(_time_of_day, weather.light, weather.grey)
	if terrain.water_material:
		terrain.water_material.set_shader_parameter("daylight", day_light)

	player.set_torch_lit(day_light < 0.5)
	player.set_night(is_night())
	_play_background(day_light)


## Music and the sounds of the night.
func _play_background(day_light: float) -> void:
	var fight: bool = wildlife.danger_near(player.global_position, 30.0)
	Sound.background("music_day", 0.5 if day_light > 0.5 and not fight else 0.0)
	Sound.background("music_night", 0.7 if day_light <= 0.5 or fight else 0.0)
	Sound.background("night", 0.45 if day_light <= 0.5 else 0.0)
	Sound.background("fire", 0.6 if fire_near(player.global_position, 7.0) != null else 0.0)


## Until the morning, or until the horn of the raiders wakes the player.
func sleep() -> void:
	if wildlife.raid_is_coming():
		_sleep_until(Wildlife.RAID_TIME + 0.001, tr("أيقظك بوق الغزاة! دافع عن بيتك"))
	else:
		_sleep_until(MORNING, tr("نمت حتى الصباح"))


## The night passes in one moment; the body still gets hungry and thirsty.
func _sleep_until(time: float, news: String) -> void:
	var part := (time - _time_of_day) / (MORNING - 0.5)
	_time_of_day = time
	wildlife.clear()
	player.hunger = maxf(5.0, player.hunger - 15.0 * part)
	player.thirst = maxf(5.0, player.thirst - 20.0 * part)
	player.stamina = 100.0
	GameEvents.show_message(news)
	save_game()
