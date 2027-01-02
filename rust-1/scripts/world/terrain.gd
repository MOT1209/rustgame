extends Node3D
## The island: beach, grassland, mountains, snow, swamp and dry land, with a
## ring road. The same seed always gives the same island; the places of the
## story are always where they are, the land around them is not.

const TERRAIN_SHADER := preload("res://shaders/terrain.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")

const SIZE := 360.0
const SEGMENTS := 160
const ISLAND_RADIUS := 134.0
const SEA_FLOOR := -6.0
const ROAD_RADIUS := 68.0
const ROAD_WOBBLE := 6.0
const ROAD_HEIGHT := 2.6

## Where snow, swamp and dry land lie. A seed shuffles them.
const REGIONS: Array[Vector2] = [Vector2(-66, -70), Vector2(-72, 52), Vector2(82, -56)]
const FIRST_SEED := 1337

const GRASS := Color(0.41, 0.55, 0.25)
const SNOW := Color(0.80, 0.86, 0.93)
const SWAMP := Color(0.37, 0.43, 0.25)
const DRY := Color(0.72, 0.53, 0.31)

## Places that need level ground: centre -> radius.
const CLEARINGS := {
	Vector2(0, 0): 13.0,
	Vector2(50, 20): 13.0,
	Vector2(-30, 44): 9.0,
	Vector2(38, -40): 9.0,
	Vector2(-40, -26): 9.0,
	Vector2(100, -18): 11.0,  # the mine
	Vector2(-2, -98): 12.0,  # the radio tower
	Vector2(52, 70): 11.0,  # the locked depot
	Vector2(-86, -2): 13.0,  # the laboratory
}

var water_material: ShaderMaterial
var snow_center := REGIONS[0]
var swamp_center := REGIONS[1]
var dry_center := REGIONS[2]

var _noise := FastNoiseLite.new()
var _heights := PackedFloat32Array()


func _init() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 3
	_noise.frequency = 0.011


## Call this once, before anything asks for the ground.
func build(seed_value: int) -> void:
	_choose(seed_value)
	_build_ground()
	_build_water()


func _choose(seed_value: int) -> void:
	_noise.seed = seed_value
	var spots := REGIONS.duplicate()
	if seed_value != FIRST_SEED:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for i in [2, 1]:
			var j := rng.randi_range(0, i)
			var other: Vector2 = spots[j]
			spots[j] = spots[i]
			spots[i] = other
	snow_center = spots[0]
	swamp_center = spots[1]
	dry_center = spots[2]


## A random island whose beach is neither under water nor a cliff at the wreck.
static func random_seed(places: Array[Vector2]) -> int:
	var land := new()
	var found := FIRST_SEED
	for attempt in 200:
		var s := randi_range(1, 999999)
		land._choose(s)
		if places.all(func(at: Vector2) -> bool:
				var h: float = land._shape(at.x, at.y)
				return h > 1.3 and h < 4.5):
			found = s
			break
	land.free()
	return found


# --- the shape ---

static func road_offset(x: float, z: float) -> float:
	return Vector2(x, z).length() - (ROAD_RADIUS + ROAD_WOBBLE * sin(atan2(z, x) * 3.0))


static func _weight(x: float, z: float, center: Vector2, radius: float) -> float:
	return 1.0 - smoothstep(radius * 0.55, radius, Vector2(x, z).distance_to(center))


## "snow", "swamp", "dry" or "grass".
func biome_at(x: float, z: float) -> String:
	if _weight(x, z, snow_center, 62.0) > 0.5:
		return "snow"
	if _weight(x, z, swamp_center, 46.0) > 0.5:
		return "swamp"
	if _weight(x, z, dry_center, 56.0) > 0.5:
		return "dry"
	return "grass"


func _raw_height(x: float, z: float) -> float:
	var wide := _noise.get_noise_2d(x, z)
	var inland := 1.0 - Vector2(x, z).length() / ISLAND_RADIUS + wide * 0.22
	var h := lerpf(SEA_FLOOR, 1.6, smoothstep(-0.22, 0.10, inland))
	var land := smoothstep(0.06, 0.30, inland)
	h += land * (1.4 + 3.2 * absf(_noise.get_noise_2d(x * 2.0 + 300.0, z * 2.0)))
	# Mountains.
	var ridge := 1.0 - absf(_noise.get_noise_2d(x * 1.7 - 500.0, z * 1.7)) * 1.6
	h += 30.0 * pow(_weight(x, z, snow_center, 52.0), 1.4) * maxf(ridge, 0.0) * land
	h += 11.0 * _weight(x, z, dry_center, 34.0) * maxf(ridge, 0.0) * land
	# The swamp lies at sea level and is full of ponds.
	var pond := 0.7 + 3.4 * _noise.get_noise_2d(x * 4.0, z * 4.0 + 900.0)
	return lerpf(h, minf(h, pond), _weight(x, z, swamp_center, 46.0) * land)


func _shape(x: float, z: float) -> float:
	var h := _raw_height(x, z)
	h = lerpf(ROAD_HEIGHT, h, smoothstep(4.5, 13.0, absf(road_offset(x, z))))
	for center: Vector2 in CLEARINGS:
		var radius: float = CLEARINGS[center]
		var d := Vector2(x, z).distance_to(center)
		if d < radius * 1.8:
			h = lerpf(ROAD_HEIGHT, h, smoothstep(radius, radius * 1.8, d))
	return h


func _grid(ix: int, iz: int) -> float:
	return _heights[clampi(iz, 0, SEGMENTS) * (SEGMENTS + 1) + clampi(ix, 0, SEGMENTS)]


## The height of the ground mesh itself, so nothing floats or sinks.
func height_at(x: float, z: float) -> float:
	var gx := (x / SIZE + 0.5) * SEGMENTS
	var gz := (z / SIZE + 0.5) * SEGMENTS
	var ix := floori(gx)
	var iz := floori(gz)
	var fx := gx - ix
	var fz := gz - iz
	var h01 := _grid(ix, iz + 1)
	var h10 := _grid(ix + 1, iz)
	if fx + fz <= 1.0:
		var h00 := _grid(ix, iz)
		return h00 + (h10 - h00) * fx + (h01 - h00) * fz
	var h11 := _grid(ix + 1, iz + 1)
	return h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz)


func slope_at(x: float, z: float) -> float:
	var dx := height_at(x + 1.0, z) - height_at(x - 1.0, z)
	var dz := height_at(x, z + 1.0) - height_at(x, z - 1.0)
	return Vector2(dx, dz).length() * 0.5


func color_at(x: float, z: float, h: float) -> Color:
	var c := GRASS
	c = c.lerp(DRY, _weight(x, z, dry_center, 56.0))
	c = c.lerp(SWAMP, _weight(x, z, swamp_center, 50.0))
	return c.lerp(SNOW, maxf(_weight(x, z, snow_center, 62.0), smoothstep(13.0, 17.0, h)))


# --- the meshes ---

func _build_ground() -> void:
	var step := SIZE / SEGMENTS
	var row := SEGMENTS + 1
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for iz in row:
		for ix in row:
			var x := -SIZE * 0.5 + ix * step
			var z := -SIZE * 0.5 + iz * step
			var h := _shape(x, z)
			_heights.append(h)
			verts.append(Vector3(x, h, z))
			var ground_color := color_at(x, z, h)
			# The alpha tells the shader where the shore is sand, not mud.
			ground_color.a = 1.0 - _weight(x, z, swamp_center, 50.0)
			colors.append(ground_color)
	var normals := PackedVector3Array()
	for iz in row:
		for ix in row:
			normals.append(Vector3(_grid(ix - 1, iz) - _grid(ix + 1, iz), step * 2.0,
					_grid(ix, iz - 1) - _grid(ix, iz + 1)).normalized())
	var indices := PackedInt32Array()
	for iz in SEGMENTS:
		for ix in SEGMENTS:
			var i := iz * row + ix
			indices.append_array([i + row, i, i + 1, i + row, i + 1, i + row + 1])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	mat.set_shader_parameter("road_radius", ROAD_RADIUS)
	mat.set_shader_parameter("road_wobble", ROAD_WOBBLE)
	mesh.surface_set_material(0, mat)

	var ground := MeshInstance3D.new()
	ground.name = "TerrainMesh"
	ground.mesh = mesh
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)

	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 1
	var collision := CollisionShape3D.new()
	collision.shape = mesh.create_trimesh_shape()
	body.add_child(collision)
	add_child(body)


func _build_water() -> void:
	var low := SEA_FLOOR
	var high := 4.0
	var image := Image.create(SEGMENTS + 1, SEGMENTS + 1, false, Image.FORMAT_RH)
	for iz in SEGMENTS + 1:
		for ix in SEGMENTS + 1:
			var v := clampf(inverse_lerp(low, high, _grid(ix, iz)), 0.0, 1.0)
			image.set_pixel(ix, iz, Color(v, v, v))
	water_material = ShaderMaterial.new()
	water_material.shader = WATER_SHADER
	water_material.set_shader_parameter("height_map", ImageTexture.create_from_image(image))
	water_material.set_shader_parameter("map_size", SIZE)
	water_material.set_shader_parameter("map_low", low)
	water_material.set_shader_parameter("map_high", high)

	var plane := PlaneMesh.new()
	plane.size = Vector2(1600, 1600)
	plane.material = water_material
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = plane
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
