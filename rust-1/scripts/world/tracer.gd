class_name Tracer
extends RefCounted
## The short line and the flash of a shot. Only to look at.

const TIME := 0.09


static func show_shot(world: Node, from: Vector3, to: Vector3) -> void:
	var line := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.02, 0.02, from.distance_to(to))
	line.mesh = box
	var bright := StandardMaterial3D.new()
	bright.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bright.albedo_color = Color(1.0, 0.88, 0.55)
	line.material_override = bright
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(line)
	line.global_position = (from + to) * 0.5
	if absf((to - from).normalized().y) < 0.99:
		line.look_at(to)
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.75, 0.40)
	flash.light_energy = 3.0
	flash.omni_range = 5.0
	world.add_child(flash)
	flash.global_position = from
	for node: Node in [line, flash]:
		node.create_tween().tween_callback(node.queue_free).set_delay(TIME)
