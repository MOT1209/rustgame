class_name Portrait
extends TextureRect
## The survivor on a screen: in the bag and when a new game starts.

var body: Node3D
var _view: SubViewport


static func make(parent: Node, r: Rect2, look: Dictionary, worn: Array, tool := "") -> Portrait:
	var p := Portrait.new()
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p._view = SubViewport.new()
	p._view.size = Vector2i(r.size * 1.5)
	p._view.own_world_3d = true
	p._view.transparent_bg = true
	p._view.msaa_3d = Viewport.MSAA_4X
	p.add_child(p._view)
	p.body = load("res://scripts/player/survivor.gd").new()
	p.body.dress(worn, tool, look)
	p.body.rotation.y = PI - 0.35
	p._view.add_child(p.body)
	var camera := Camera3D.new()
	camera.fov = 26.0
	camera.transform = Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(0, 1.22, 4.75))
	p._view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.7, 0.5, 0)
	light.light_energy = 0.65
	p._view.add_child(light)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.5
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	p._view.add_child(world_env)
	p.texture = p._view.get_texture()
	parent.add_child(p)
	return p
