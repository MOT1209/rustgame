class_name Portrait
extends TextureRect
## The player's own person on a screen.

const Survivor := preload("res://scripts/player/survivor.gd")


static func make(parent: Node, r: Rect2, look: Dictionary) -> Portrait:
	var view := SubViewport.new()
	view.size = Vector2i(r.size * 1.5)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	var body := Survivor.new()
	body.look = look
	body.rotation.y = PI - 0.35
	view.add_child(body)
	var camera := Camera3D.new()
	camera.fov = 26.0
	camera.transform = Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(0, 1.22, 4.75))
	view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.7, 0.5, 0)
	light.light_energy = 0.65
	view.add_child(light)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.5
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	view.add_child(world_env)
	var picture := Portrait.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.position = r.position
	picture.size = r.size
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.add_child(view)
	picture.texture = view.get_texture()
	parent.add_child(picture)
	return picture
