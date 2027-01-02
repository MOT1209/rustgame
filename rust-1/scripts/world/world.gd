extends Node3D
## World root: fills the island with trees, stones, houses and loot, and runs
## the day/night cycle. Everything is placed from `world_seed`, so the same
## seed always gives the same world.

const RESOURCE_PROTOTYPE := preload("res://scenes/world/resource_node.tscn")
const PICKUP_PROTOTYPE := preload("res://scenes/world/pickup.tscn")
const GRASS_SHADER := preload("res://shaders/grass.gdshader")
const ResourceNode := preload("res://scripts/world/resource_node.gd")
const WorldSave := preload("res://scripts/world/world_save.gd")
const GameMenu := preload("res://scripts/ui/game_menu.gd")
const TouchControls := preload("res://scripts/ui/touch_controls.gd")
const PauseMenu := preload("res://scripts/ui/pause_menu.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Config := preload("res://scripts/core/config.gd")

const Place := preload("res://scripts/world/place.gd")
const SkyWeather := preload("res://scripts/world/sky_weather.gd")
const QuestLog := preload("res://scripts/world/quest_log.gd")
## Where the places stand and which way they look.
const PLACES := {"relay": [Vector2(18, 96), 0.15], "lab": [Vector2(-92, -40), -1.95]}
const Wildlife := preload("res://scripts/world/wildlife.gd")

const LAND_RADIUS := 118.0
const TREE_COUNT := 210
const ROCK_COUNT := 46
const ORE_COUNT := 14  # of each ore
const BARREL_COUNT := 26
const CRYSTAL_COUNT := 7
const HEMP_COUNT := 30
const BERRY_COUNT := 24
const GRASS_COUNT := 9000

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

const LOOT_RESPAWN := 600.0  # seconds
const BLOCKED_RETRY := 1.0  # a blocked spot is not checked again every frame
const STRUCTURES := {
	"Tent": preload("res://scenes/world/tent.tscn"),
	"Bonfire": preload("res://scenes/world/bonfire.tscn"),
	"Box": preload("res://scenes/world/storage_box.tscn"),
}
const Station := preload("res://scripts/world/station.gd")
## Placed things that are built in code: see Station.make.
const STATIONS := ["furnace", "recycler", "workbench", "workbench2", "research_table", "bed", "shelf", "lantern", "rug",
		"high_fence", "fence_gate", "sack"]
const BuildingPiece := preload("res://scripts/world/building_piece.gd")
const CUPBOARD_RADIUS := 25.0

## Set by the main menu: load the saved game instead of starting a new one.
static var continue_saved := false
## The look chosen for a new game.
static var new_look := {}

@export var world_seed := 2027
## Tests point this at their own file.
@export var save_key := Config.SAVE_KEY

var day := 1
var menu: GameMenu
var wildlife: Wildlife
var weather: SkyWeather
var quests: QuestLog
var places: Dictionary = {}
## The bag that lies where the player last died, or null.
var sack: Node3D
var rules := BuildRules.new()
## Harvested nodes and collected loot: number -> seconds until it is back.
var regrowing: Dictionary = {}
var loot_waiting: Dictionary = {}

var _node_spots: Array[Dictionary] = []
var _loot_spots: Array[Dictionary] = []
var _live_nodes: Dictionary = {}
var _live_loot: Dictionary = {}
var _autosave := Config.AUTOSAVE_INTERVAL
var _grass: Array[MultiMeshInstance3D] = []

## 0..1 (0.25 = noon, 0.5 = sunset). The day length and the start time are
## shared with the JS game.
var _time_of_day := Config.DAY_START_TIME / Config.DAY_LENGTH
var _rng := RandomNumberGenerator.new()
var _sky: ShaderMaterial
var _lamp_wait := 0.0

@onready var sun: DirectionalLight3D = $Sun
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var player: Node3D = $Player
@onready var terrain: Terrain = $Terrain


func _ready() -> void:
	add_to_group("world")
	var saved := SaveSystem.read(save_key) if continue_saved else {}
	continue_saved = false
	Inventory.reset()
	if not saved.is_empty():
		WorldSave.prepare(self, saved)
	_rng.seed = world_seed
	_sky = world_env.environment.sky.sky_material
	player.place_at(start_spot())
	_spawn_landmarks()
	_spawn_resources()
	_spawn_crystals()
	_spawn_loot()
	_spawn_grass()
	_spawn_plants()
	wildlife = Wildlife.new()
	wildlife.name = "Wildlife"
	add_child(wildlife)
	_spawn_places()
	weather = SkyWeather.new()
	add_child(weather)
	quests = QuestLog.new()
	add_child(quests)
	if OS.has_feature("mobile"):
		sun.directional_shadow_max_distance = 45.0
	menu = GameMenu.new()
	add_child(menu)
	add_child(PauseMenu.new())
	add_child(TouchControls.new())
	player.set_look(new_look)
	if saved.is_empty():
		GameEvents.show_message("اجمع الخشب والحجر، ثم اضغط %s للتصنيع" % Controls.hint("craft_menu"))
	else:
		WorldSave.restore(self, saved)
		GameEvents.show_message("أهلًا بعودتك! اليوم %d" % day)
	_tick_day_night(0.0)
	GameEvents.notify_day(day)


## Where a new game begins.
func start_spot() -> Vector3:
	return Vector3(0, terrain.height_at(0, 0) + 0.2, 0)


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


# --- things the player builds ---

func add_structure(kind: String, pos: Vector3, turn: float, items = []) -> Node3D:
	if not STRUCTURES.has(kind) and not kind in STATIONS:
		return null
	var node: Node3D = STRUCTURES[kind].instantiate() if STRUCTURES.has(kind) else Station.make(kind)
	node.set_meta("structure", kind)
	node.position = pos
	node.rotation.y = turn
	add_child(node)
	if node.get("storage") != null:
		_fill_storage(node, items)
	return node


func _fill_storage(node: Node, items) -> void:
	if items is Array:
		node.storage.load_array(items)


## Everything the player carried waits where he died.
func drop_sack(at: Vector3, items: Array) -> void:
	if items.is_empty():
		return
	at.y = maxf(at.y if at.y > -40.0 else 0.0, maxf(terrain.height_at(at.x, at.z), -0.5))
	sack = add_structure("sack", at, 0.0, items)


## Something lying on the ground until the player walks over it. It is saved.
func drop_item(id: String, count: int, wear: int, at: Vector3) -> Node3D:
	if id.is_empty() or count <= 0:
		return null
	var pickup: Node3D = PICKUP_PROTOTYPE.instantiate()
	pickup.item_id = id
	pickup.amount = count
	pickup.wear = wear
	pickup.position = at
	pickup.add_to_group("dropped")
	add_child(pickup)
	return pickup


## A house piece in a slot of the building grid.
func add_piece(entry: Dictionary, tier := "Twig", saved := {}) -> Node3D:
	rules.add(entry)
	var piece := BuildingPiece.new()
	piece.setup(entry, tier)
	piece.set_meta("structure", "Piece")
	add_child(piece)
	if saved.has("health"):
		piece.set_tier(tier, saved["health"])
	if not saved.is_empty():
		piece.age = float(saved.get("age", BuildingPiece.FREE_TIME))
	if saved.get("open", false) == true:
		piece.is_open = true
	if saved.get("door", false) == true:
		piece.hang_door()
	if piece.storage:
		_fill_storage(piece, saved.get("items", []))
	if entry["piece"] in BuildRules.GROUND:
		_clear_grass(piece.position)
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
		GameEvents.show_message("انهارت %d قطع كانت فوقها" % gone.size())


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


## What a collapsing cupboard held goes back to the bag. What does not fit
## there waits in a box on the spot.
func _drop_storage(piece: Node) -> void:
	if piece.storage == null:
		return
	var rest := []
	for item in piece.storage.to_array():
		var left: int = item["count"] - Inventory.add_up_to(item["id"], item["count"])
		if left > 0:
			rest.append({"id": item["id"], "count": left})
	if not rest.is_empty():
		add_structure("Box", piece.position, piece.rotation.y, rest)


## Why no foundation can stand in this cell ("" = free).
func blocked_reason(cell: Vector2i) -> String:
	var at := Vector2(cell) * BuildRules.CELL
	var reserved := reserved_reason(at)
	if not reserved.is_empty():
		return reserved
	for node: Node3D in _live_nodes.values():
		if is_instance_valid(node) and absf(node.position.x - at.x) < 2.3 and absf(node.position.z - at.y) < 2.3:
			return "أزل ما يسد المكان أولًا"
	# What was put on the ground here would end up inside the foundation.
	for node: Node3D in structures():
		if node.get_meta("structure") != "Piece" and absf(node.position.x - at.x) < 1.8 and absf(node.position.z - at.y) < 1.8 \
				and node.position.y < terrain.height_at(node.position.x, node.position.z) + 0.6:
			return "أزل ما يسد المكان أولًا"
	return ""


## Road, places and old houses: nothing is built or put down there.
func reserved_reason(at: Vector2) -> String:
	if absf(Terrain.road_offset(at.x, at.y)) < 5.6:
		return "لا يمكن البناء على الشارع"
	if at.distance_to(STATION) < 14.0:
		return "المكان محجوز"
	for id in PLACES:
		if at.distance_to(PLACES[id][0]) < 18.0:
			return "المكان محجوز"
	for cabin in CABINS:
		if at.distance_to(cabin[0]) < 7.0:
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
			_drop_storage(piece)
			remove_piece(piece)
	if not weak.is_empty():
		GameEvents.show_message("بيتك يتآكل! ضع مواد في خزانة الحماية")


func _clear_grass(at: Vector3) -> void:
	for node in _grass:
		var multi: MultiMesh = node.multimesh
		for i in multi.instance_count:
			var t := multi.get_instance_transform(i)
			if absf(t.origin.x - at.x) < 1.8 and absf(t.origin.z - at.z) < 1.8:
				multi.set_instance_transform(i, t.scaled_local(Vector3.ONE * 0.001))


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

## Every lamp is worked out for the whole ground, so the far ones are off.
func _dim_far_lights(delta: float) -> void:
	_lamp_wait -= delta
	if _lamp_wait > 0.0:
		return
	_lamp_wait = 0.5
	var eyes := player.global_position
	for lamp: Light3D in get_tree().get_nodes_in_group("far_light"):
		lamp.visible = lamp.global_position.distance_squared_to(eyes) < 32.0 * 32.0


func _process(delta: float) -> void:
	_dim_far_lights(delta)
	_tick_day_night(delta)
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
	return false


## A spot beside the ring road.
func _roadside() -> Vector3:
	var a := _rng.randf() * TAU
	var side := 5.2 if _rng.randf() < 0.5 else -5.2
	var r := Terrain.ROAD_RADIUS + Terrain.ROAD_WOBBLE * sin(a * 3.0) + side
	var x := cos(a) * r
	var z := sin(a) * r
	return Vector3(x, terrain.height_at(x, z), z)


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


func _spawn_places() -> void:
	for id in ["station"] + PLACES.keys():
		var place := Place.new()
		place.kind = id
		place.name = id.capitalize()
		var at: Vector2 = STATION if id == "station" else PLACES[id][0]
		place.position = Vector3(at.x, terrain.height_at(at.x, at.y), at.y)
		place.rotation.y = 1.19 if id == "station" else PLACES[id][1]
		add_child(place)
		places[id] = place


func is_radioactive(at: Vector3) -> bool:
	return places.has("lab") and places["lab"].is_radioactive(at)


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


## Fallen stars: glowing violet crystals in a ring of burnt stones.
func _spawn_crystals() -> void:
	for i in CRYSTAL_COUNT:
		var holder := Node3D.new()
		holder.name = "Crystal"
		holder.position = _spot(0.35, 4.0)
		var gem := MeshInstance3D.new()
		gem.mesh = GameModels.crystal()
		gem.material_override = MeshBuilder.material(0.02, Color(0.55, 0.20, 0.95), 0.55)
		holder.add_child(gem)
		holder.add_child(GameModels.show(GameModels.crater_stones(), 0.02))
		var light := OmniLight3D.new()
		light.position.y = 1.2
		light.light_color = Color(0.70, 0.35, 1.0)
		light.light_energy = 1.0
		light.omni_range = 7.0
		light.add_to_group("far_light")
		holder.add_child(light)
		add_child(holder)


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
	_live_loot[id] = pickup


func _near_cabin(pos: Vector3) -> bool:
	for entry in CABINS:
		if Vector2(pos.x, pos.z).distance_to(entry[0]) < 4.6:
			return true
	for id in PLACES:
		if Vector2(pos.x, pos.z).distance_to(PLACES[id][0]) < 9.0:
			return true
	return false


## Grass is split into tiles, so the tiles behind the camera are not drawn.
func _spawn_grass() -> void:
	var material := ShaderMaterial.new()
	material.shader = GRASS_SHADER
	var tiles: Dictionary = {}
	for i in GRASS_COUNT:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * LAND_RADIUS
		var pos := Vector3(cos(a) * r, 0, sin(a) * r)
		pos.y = terrain.height_at(pos.x, pos.z)
		if pos.y < 1.7 or pos.y > 11.0 or absf(Terrain.road_offset(pos.x, pos.z)) < 4.6 \
				or Vector2(pos.x, pos.z).distance_to(STATION) < 12.5 or _near_cabin(pos) \
				or terrain.slope_at(pos.x, pos.z) > 0.6 or terrain.biome_at(pos.x, pos.z) == "snow":
			continue
		var key := Vector2i(floori(pos.x / 40.0), floori(pos.z / 40.0))
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.7)), pos))
	for key: Vector2i in tiles:
		var mid := Vector2(key) * 40.0 + Vector2(20, 20)
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = GameModels.tuft(terrain.color_at(mid.x, mid.y, 3.0))
		multi.instance_count = tiles[key].size()
		for i in tiles[key].size():
			multi.set_instance_transform(i, tiles[key][i])
		if OS.has_feature("mobile"):
			multi.visible_instance_count = multi.instance_count / 2
		var node := MultiMeshInstance3D.new()
		node.name = "Grass"
		node.multimesh = multi
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 95.0
		add_child(node)
		_grass.append(node)


# --- day and night ---

## The cold part of the night — the same window as DayNight.isNight in the JS game.
func is_night() -> bool:
	return _time_of_day > 0.5 and _time_of_day < 0.9


func _tick_day_night(delta: float) -> void:
	_time_of_day += delta / Config.DAY_LENGTH
	if _time_of_day >= 1.0:
		_time_of_day -= 1.0
		day += 1
		GameEvents.notify_day(day)
		_daily_upkeep()
	var angle := _time_of_day * TAU
	var elevation := sin(angle)  # >0 day, <0 night
	var day := smoothstep(-0.12, 0.25, elevation)
	var dusk := clampf(1.0 - absf(elevation - 0.06) / 0.24, 0.0, 1.0)
	# By night the same light is the moon, on the far side of the sky.
	var arc := -angle if elevation >= 0.0 else -angle + PI
	sun.rotation = Vector3(arc, PI * 0.22, 0)  # sunrise 0, noon straight down
	sun.light_energy = maxf(lerpf(0.0, 0.62, smoothstep(0.0, 0.2, elevation)), 0.22 * smoothstep(0.0, 0.2, -elevation))
	sun.light_color = Color(0.62, 0.74, 1.0) if elevation < 0.0 else Color(1.0, 0.96, 0.86).lerp(Color(1.0, 0.62, 0.36), dusk)

	var env := world_env.environment
	var gloom := weather.light if weather else 1.0
	sun.light_energy *= gloom
	env.fog_density = 0.0022 * (weather.fog if weather else 1.0)
	env.ambient_light_energy = lerpf(0.34, 0.52, day) * lerpf(1.0, gloom, 0.5) + (weather.flash() * 0.9 if weather else 0.0)
	env.ambient_light_color = Color(0.36, 0.46, 0.76).lerp(Color(0.74, 0.80, 0.92), day)
	env.fog_light_color = Color(0.09, 0.14, 0.24).lerp(Color(0.66, 0.83, 0.88), day).lerp(Color(0.92, 0.62, 0.45), dusk * 0.5).lerp(Color(0.40, 0.45, 0.50), (1.0 - gloom) * 0.8 * day)
	_sky.set_shader_parameter("daylight", day * lerpf(1.0, gloom, 0.7))
	_sky.set_shader_parameter("dusk", dusk)
	_sky.set_shader_parameter("cloud_shift", _time_of_day * 9.0)
	if terrain.water_material:
		terrain.water_material.set_shader_parameter("daylight", day)

	player.set_torch_lit(elevation < 0.05)
	player.set_night(is_night())
