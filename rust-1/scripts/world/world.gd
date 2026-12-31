extends Node3D
## World root: fills the island with trees, stones, houses and loot, and runs
## the day/night cycle. Everything is placed from `world_seed`, so the same
## seed always gives the same world.

const RESOURCE_PROTOTYPE := preload("res://scenes/world/resource_node.tscn")
const PICKUP_PROTOTYPE := preload("res://scenes/world/pickup.tscn")
const GRASS_SHADER := preload("res://shaders/grass.gdshader")
const ResourceNode := preload("res://scripts/world/resource_node.gd")
const Terrain := preload("res://scripts/world/terrain.gd")
const Config := preload("res://scripts/core/config.gd")

const LAND_RADIUS := 118.0
const TREE_COUNT := 210
const ROCK_COUNT := 46
const ORE_COUNT := 14  # of each ore
const BARREL_COUNT := 26
const CRYSTAL_COUNT := 7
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

@export var world_seed := 2027

## 0..1 (0.25 = noon, 0.5 = sunset). The day length and the start time are
## shared with the JS game.
var _time_of_day := Config.DAY_START_TIME / Config.DAY_LENGTH
var _rng := RandomNumberGenerator.new()
var _sky: ShaderMaterial

@onready var sun: DirectionalLight3D = $Sun
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var player: Node3D = $Player
@onready var terrain: Terrain = $Terrain


func _ready() -> void:
	_rng.seed = world_seed
	_sky = world_env.environment.sky.sky_material
	player.place_at(Vector3(0, terrain.height_at(0, 0) + 0.2, 0))
	_spawn_landmarks()
	_spawn_resources()
	_spawn_crystals()
	_spawn_loot()
	_spawn_grass()
	_tick_day_night(0.0)
	GameEvents.show_message("Survive! Hit trees and stones, build (Q), heal (B).")


func _process(delta: float) -> void:
	_tick_day_night(delta)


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


func _add_resource(kind: int, pos: Vector3, size: float) -> void:
	var node: Node3D = RESOURCE_PROTOTYPE.instantiate()
	node.kind = kind
	node.variant = _rng.randi_range(0, 11)
	node.biome = terrain.biome_at(pos.x, pos.z)
	node.position = pos - Vector3(0, 0.05, 0)
	node.rotation.y = _rng.randf() * TAU
	node.scale = Vector3.ONE * size
	add_child(node)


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
		holder.add_child(light)
		add_child(holder)


func _spawn_loot() -> void:
	for item_id in LOOT:
		for i in LOOT[item_id]:
			var pickup: Node3D = PICKUP_PROTOTYPE.instantiate()
			pickup.item_id = item_id
			pickup.position = (_roadside() if i % 2 == 0 else _spot()) + Vector3(0, 0.1, 0)
			add_child(pickup)


func _near_cabin(pos: Vector3) -> bool:
	for entry in CABINS:
		if Vector2(pos.x, pos.z).distance_to(entry[0]) < 4.6:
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
		var node := MultiMeshInstance3D.new()
		node.name = "Grass"
		node.multimesh = multi
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 95.0
		add_child(node)


# --- day and night ---

## The cold part of the night — the same window as DayNight.isNight in the JS game.
func is_night() -> bool:
	return _time_of_day > 0.5 and _time_of_day < 0.9


func _tick_day_night(delta: float) -> void:
	_time_of_day = fmod(_time_of_day + delta / Config.DAY_LENGTH, 1.0)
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
	env.ambient_light_energy = lerpf(0.34, 0.52, day)
	env.ambient_light_color = Color(0.36, 0.46, 0.76).lerp(Color(0.74, 0.80, 0.92), day)
	env.fog_light_color = Color(0.09, 0.14, 0.24).lerp(Color(0.66, 0.83, 0.88), day).lerp(Color(0.92, 0.62, 0.45), dusk * 0.5)
	_sky.set_shader_parameter("daylight", day)
	_sky.set_shader_parameter("dusk", dusk)
	_sky.set_shader_parameter("cloud_shift", _time_of_day * 9.0)
	if terrain.water_material:
		terrain.water_material.set_shader_parameter("daylight", day)

	player.set_torch_lit(elevation < 0.05)
	player.set_night(is_night())
