extends Node
## With a gamepad the left stick moves the mouse in every menu and A clicks.

const SPEED := 900.0  # pixels per second


func _process(delta: float) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		return
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() > 0.2:
		get_viewport().warp_mouse(get_viewport().get_mouse_position() + stick * stick.length() * SPEED * delta)


func _input(event: InputEvent) -> void:
	if not (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A) or Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		return
	get_viewport().set_input_as_handled()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = event.pressed
	click.position = get_viewport().get_screen_transform() * get_viewport().get_mouse_position()
	click.global_position = click.position
	Input.parse_input_event(click)
