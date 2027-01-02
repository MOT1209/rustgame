class_name SkyLight
extends RefCounted
## The light of every hour: sun, moon, sky colours and fog.

const STORM_SKY := Color(0.46, 0.50, 0.56)

var _sun: DirectionalLight3D
var _env: Environment
var _sky: ShaderMaterial


func _init(sun: DirectionalLight3D, env: Environment) -> void:
	_sun = sun
	_env = env
	_sky = env.sky.sky_material


## time: 0..1 (0.25 = noon, 0.5 = sunset). light and grey come from Weather.
## Returns how much daylight there is, 0..1.
func paint(time: float, light: float, grey: float) -> float:
	var angle := time * TAU
	var elevation := sin(angle)  # >0 day, <0 night
	var day := smoothstep(-0.12, 0.25, elevation)
	var dusk := clampf(1.0 - absf(elevation - 0.06) / 0.24, 0.0, 1.0) * (1.0 - grey)
	# By night the same light is the moon, on the far side of the sky.
	var arc := -angle if elevation >= 0.0 else -angle + PI
	_sun.rotation = Vector3(arc, PI * 0.22, 0)  # sunrise 0, noon straight down
	_sun.light_energy = light * maxf(lerpf(0.0, 0.62, smoothstep(0.0, 0.2, elevation)), 0.22 * smoothstep(0.0, 0.2, -elevation))
	_sun.light_color = Color(0.62, 0.74, 1.0) if elevation < 0.0 else Color(1.0, 0.96, 0.86).lerp(Color(1.0, 0.62, 0.36), dusk)
	_env.ambient_light_energy = lerpf(0.34, 0.52, day) * lerpf(1.0, light, 0.4)
	_env.ambient_light_color = Color(0.36, 0.46, 0.76).lerp(Color(0.74, 0.80, 0.92), day)
	var fog := Color(0.09, 0.14, 0.24).lerp(Color(0.66, 0.83, 0.88), day).lerp(Color(0.92, 0.62, 0.45), dusk * 0.5)
	_env.fog_light_color = fog.lerp(STORM_SKY * maxf(day, 0.15), grey * 0.7)
	_env.fog_density = lerpf(0.0022, 0.0075, grey)
	_sky.set_shader_parameter("daylight", day)
	_sky.set_shader_parameter("dusk", dusk)
	_sky.set_shader_parameter("grey", grey)
	_sky.set_shader_parameter("cloud_shift", time * 9.0)
	return day
