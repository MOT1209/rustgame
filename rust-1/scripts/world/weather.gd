class_name Weather
extends Node3D
## Sun, clouds and rain over the island, and snow in the mountains. The states
## and how long they last come from data/seed/weather_states.json.

const DATA_PATH := "res://data/seed/weather_states.json"
const CHANGE := 0.12  # per second: how fast the sky turns grey
const DROPS := 420
const ROOF := 30.0

## 1 = bright, less under clouds.
var light := 1.0
## How grey the sky is, 0..1.
var grey := 0.0
var raining := false
var state := "clear"
var left := 120.0

var _states: Dictionary = {}
var _shortest := 90.0
var _longest := 240.0
var _rain: CPUParticles3D
var _snow: CPUParticles3D
var _thunder := 20.0
var _rng := RandomNumberGenerator.new()

@onready var world: Node3D = get_parent()


func _ready() -> void:
	_rng.randomize()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	_shortest = data["minDuration"]
	_longest = data["maxDuration"]
	for entry in data["states"]:
		_states[entry["id"]] = entry
	_rain = _particles(Vector3(0.012, 0.55, 0.012), Color(0.72, 0.82, 0.95, 0.55), 20.0, 0.9)
	_snow = _particles(Vector3(0.05, 0.05, 0.05), Color(1, 1, 1, 0.9), 2.2, 6.0)
	_snow.direction = Vector3(0.4, -1, 0.2)
	_snow.spread = 25.0


func _particles(size: Vector3, color: Color, speed: float, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = color
	mesh.material = paint
	p.mesh = mesh
	p.amount = DROPS / 2 if Settings.quality == "low" else DROPS
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(14, 1, 14)
	p.direction = Vector3.DOWN
	p.spread = 1.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = speed
	p.initial_velocity_max = speed * 1.15
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _process(delta: float) -> void:
	left -= delta
	if left <= 0.0:
		_next()
	var goal: float = _states[state]["lightMod"]
	light = move_toward(light, goal, delta * CHANGE)
	grey = clampf((1.0 - light) * 1.8, 0.0, 1.0)
	var at: Vector3 = world.player.global_position
	var cold := in_snow(at)
	var covered := under_roof(world.player)
	_rain.global_position = at + Vector3(0, 13, 0)
	_snow.global_position = at + Vector3(0, 9, 0)
	_rain.emitting = raining and not cold and not covered
	_snow.emitting = cold and not covered
	Sound.background("rain", (0.25 if covered else 0.7) if raining and not cold else 0.0)
	if raining:
		_thunder -= delta
		if _thunder <= 0.0:
			_thunder = _rng.randf_range(25.0, 60.0)
			Sound.play("thunder")


func in_snow(at: Vector3) -> bool:
	return world.terrain.biome_at(at.x, at.z) == "snow"


## The player gets wet: rain, and no roof above his head.
func wets(who: Node3D) -> bool:
	return raining and not in_snow(who.global_position) and not under_roof(who)


func under_roof(who: Node3D) -> bool:
	var from := who.global_position + Vector3(0, 1.9, 0)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * ROOF, 1)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _next() -> void:
	var total := 0.0
	for id in _states:
		total += float(_states[id]["weight"])
	var pick := _rng.randf() * total
	for id in _states:
		pick -= float(_states[id]["weight"])
		if pick <= 0.0:
			change_to(id)
			return


func change_to(id: String, seconds := 0.0) -> void:
	if not _states.has(id):
		return
	state = id
	raining = id in ["rain", "storm"]
	left = seconds if seconds > 0.0 else _rng.randf_range(_shortest, _longest)
