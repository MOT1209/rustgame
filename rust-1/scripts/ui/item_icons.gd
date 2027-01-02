class_name ItemIcons
extends RefCounted
## Pictures of the items and building pieces, taken once from their own models.

const SIZE := 192
## Long things look better lying across the icon.
const LEAN := {"stone_hatchet": -0.6, "stone_pickaxe": -0.6, "hammer": -0.6, "spear": -0.75,
		"torch": -0.5, "machete": -0.6, "bow": -0.4, "pipe": -0.7,
		"club": -0.6, "sword": -0.6, "iron_axe": -0.6, "iron_pickaxe": -0.6}

static var _cache: Dictionary = {}


static func item(id: String) -> Texture2D:
	if not _cache.has(id):
		var pitch := 0.75 if id in ["building_plan", "map", "compass"] else 0.35
		var yaw := 1.1 if LEAN.has(id) else 0.6
		if Fixtures.ALL.has(id) or ItemModels.SUITS.has(id) or id == "shield":
			yaw += PI  # these look along -Z
		_cache[id] = _shoot(ItemModels.node(id), yaw, pitch, LEAN.get(id, 0.0))
	return _cache[id].get_texture()


static func person(id: String) -> Texture2D:
	var key := "person/" + id
	if not _cache.has(key):
		_cache[key] = _shoot(PeopleModels.make(id), PI + 0.4, 0.15, 0.0)
	return _cache[key].get_texture()


static func piece(id: String, tier := "Wood") -> Texture2D:
	var key := "piece/" + id + tier
	if not _cache.has(key):
		if id == "tent":
			return item("tent")
		_cache[key] = _shoot(GameModels.show(BuildingModels.mesh(id, tier), 0.03), 0.65, 0.45, 0.0)
	return _cache[key].get_texture()


static func _bounds(node: Node, at: Transform3D) -> AABB:
	var box := AABB()
	if node is Node3D:
		at = at * node.transform
	if node is MeshInstance3D and node.mesh:
		box = at * node.get_aabb()
	for child in node.get_children():
		var part := _bounds(child, at)
		if part.size != Vector3.ZERO:
			box = part if box.size == Vector3.ZERO else box.merge(part)
	return box


static func _shoot(model: Node3D, yaw: float, pitch: float, lean: float) -> SubViewport:
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var box := _bounds(model, Transform3D.IDENTITY)
	var holder := Node3D.new()
	holder.basis = Basis(Vector3.BACK, lean) * Basis(Vector3.UP, yaw)
	model.position -= box.get_center()
	holder.add_child(model)
	view.add_child(holder)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(box.size.length() * 0.94, 0.05)
	camera.transform = Transform3D(Basis(Vector3.RIGHT, -pitch), Vector3(0, sin(pitch), cos(pitch)) * 10.0)
	view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.8, 0.5, 0)
	light.light_energy = 0.7
	view.add_child(light)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.6
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	view.add_child(world_env)
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(view)
	_freeze(view)
	return view


## The first frames after loading come out black (no light yet): draw a few, then stop.
static func _freeze(view: SubViewport) -> void:
	for i in 10:
		await (Engine.get_main_loop() as SceneTree).process_frame
	if is_instance_valid(view):
		view.render_target_update_mode = SubViewport.UPDATE_DISABLED
