extends Node3D
## Shows the weather: light, fog, rain, thunder, and the sounds of the island.

var state := WeatherState.new()
## Tests stop the clock.
var frozen := false
var light := 1.0
var fog := 1.0
var wet := 0.0

var _rng := RandomNumberGenerator.new()
var _rain: CPUParticles3D
var _roof := false
var _look := 0.0
var _bolt := 8.0
var _flash := 0.0

@onready var world: Node3D = get_parent()


func _ready() -> void:
	_rng.randomize()
	_rain = CPUParticles3D.new()
	var drop := BoxMesh.new()
	drop.size = Vector3(0.018, 0.55, 0.018)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(0.78, 0.87, 0.97, 0.50)
	drop.material = look
	_rain.mesh = drop
	_rain.amount = 160 if OS.has_feature("mobile") else 380
	_rain.lifetime = 0.75
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = Vector3(14, 0.5, 14)
	_rain.direction = Vector3(0.08, -1, 0)
	_rain.spread = 2.0
	_rain.gravity = Vector3.ZERO
	_rain.initial_velocity_min = 17.0
	_rain.initial_velocity_max = 21.0
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.emitting = false
	add_child(_rain)


func is_raining() -> bool:
	return wet > 0.3


## Is there a roof over the player?
func is_sheltered() -> bool:
	return _roof


func _process(delta: float) -> void:
	if not frozen and state.advance(delta, _rng):
		GameEvents.show_message("تغيّر الطقس: %s" % WeatherState.NAMES[state.id])
	var data := state.data()
	light = move_toward(light, float(data.get("lightMod", 1.0)), delta * 0.05)
	fog = move_toward(fog, float(data.get("fogMod", 1.0)), delta * 0.4)
	wet = move_toward(wet, state.rain(), delta * 0.12)
	_look -= delta
	var eyes: Vector3 = world.player.global_position + Vector3(0, 1.8, 0)
	if _look <= 0.0:
		_look = 0.4
		_roof = not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, eyes + Vector3(0, 9, 0), 5)).is_empty()
	_rain.global_position = eyes + Vector3(0, 9, 0)
	_rain.emitting = wet > 0.08 and not _roof
	_rain.visible = not _roof
	_flash = move_toward(_flash, 0.0, delta * 4.0)
	if state.id == "storm":
		_bolt -= delta
		if _bolt <= 0.0:
			_bolt = _rng.randf_range(7.0, 20.0)
			_flash = 1.0
			get_tree().create_timer(_rng.randf_range(0.4, 2.0)).timeout.connect(func() -> void: Sfx.play("thunder"))
	_sounds()


func flash() -> float:
	return _flash


func _sounds() -> void:
	var night: bool = world.is_night()
	var quiet := 0.35 if _roof else 1.0
	Sfx.loop("wind", (0.10 + 0.20 * wet) * quiet)
	Sfx.loop("rain", wet * 0.55 * quiet)
	Sfx.loop("crickets", 0.16 * quiet if night and wet < 0.1 else 0.0)
	Sfx.loop("birds", 0.14 * quiet if not night and wet < 0.1 else 0.0)
	var near_fire: bool = world.player._is_near_fire()
	Sfx.loop("fire", 0.4 if near_fire else 0.0)
	# Music now and then, never over a fight.
	var calm: bool = not get_tree().get_nodes_in_group("creature").any(func(c: Node) -> bool: return c.mood in [1, 2, 3])
	Sfx.loop("music", 0.30 if calm and fmod(Time.get_ticks_msec() / 1000.0, 300.0) < 120.0 else 0.0, "Music")


func _exit_tree() -> void:
	Sfx.stop_loops()
