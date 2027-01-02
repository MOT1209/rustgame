class_name Grass
extends Node3D
## The grass of the island, split into tiles, so the tiles behind the camera
## are not drawn. It has its own random numbers: nothing else depends on it.

const SHADER := preload("res://shaders/grass.gdshader")
const Terrain := preload("res://scripts/world/terrain.gd")
const COUNT := 9000
const TILE := 40.0
const SEEN_FROM := 95.0

var _tiles: Array[MultiMeshInstance3D] = []


## bare: [[middle, radius], ...] where nothing grows.
func plant(terrain: Terrain, reach: float, bare: Array, grow_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = grow_seed
	var blades: Dictionary = {}
	for i in COUNT:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * reach
		var pos := Vector3(cos(a) * r, 0, sin(a) * r)
		pos.y = terrain.height_at(pos.x, pos.z)
		if not _grows_at(pos, terrain, bare):
			continue
		var key := Vector2i(floori(pos.x / TILE), floori(pos.z / TILE))
		if not blades.has(key):
			blades[key] = []
		blades[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.7)), pos))
	var material := ShaderMaterial.new()
	material.shader = SHADER
	for key: Vector2i in blades:
		_add_tile(terrain.color_at((key.x + 0.5) * TILE, (key.y + 0.5) * TILE, 3.0), blades[key], material)
	Settings.changed.connect(_thin_out)
	_thin_out()


func _grows_at(pos: Vector3, terrain: Terrain, bare: Array) -> bool:
	if pos.y < 1.7 or pos.y > 11.0 or absf(Terrain.road_offset(pos.x, pos.z)) < 4.6:
		return false
	for place in bare:
		if Vector2(pos.x, pos.z).distance_to(place[0]) < place[1]:
			return false
	return terrain.slope_at(pos.x, pos.z) <= 0.6 and terrain.biome_at(pos.x, pos.z) != "snow"


func _add_tile(color: Color, blades: Array, material: Material) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = GameModels.tuft(color)
	multi.instance_count = blades.size()
	for i in blades.size():
		multi.set_instance_transform(i, blades[i])
	var node := MultiMeshInstance3D.new()
	node.name = "Grass"
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = SEEN_FROM
	add_child(node)
	_tiles.append(node)


func _thin_out() -> void:
	for node in _tiles:
		node.multimesh.visible_instance_count = int(node.multimesh.instance_count * Settings.grass_part())


## Under a foundation no grass may look out.
func clear_at(at: Vector3) -> void:
	for node in _tiles:
		var multi := node.multimesh
		for i in multi.instance_count:
			var t := multi.get_instance_transform(i)
			if absf(t.origin.x - at.x) < 1.8 and absf(t.origin.z - at.z) < 1.8:
				multi.set_instance_transform(i, t.scaled_local(Vector3.ONE * 0.001))
