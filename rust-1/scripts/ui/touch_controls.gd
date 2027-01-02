extends CanvasLayer
## The phone controls while playing. A button sends the same action as its key,
## so the rest of the game does not know whether a finger or a key was used.

const LOOK := 0.0042  # radians for one pixel

var buttons: Dictionary = {}
## finger -> what it holds: a button id, "look" or "belt"
var fingers: Dictionary = {}
var _home := Vector2.ZERO
var _running := false

@onready var world: Node3D = get_parent()


func _ready() -> void:
	layer = 2
	for id in Controls.BUTTONS:
		buttons[id] = TouchButton.make(self, id)
	Controls.changed.connect(_place)
	get_viewport().size_changed.connect(_place)
	_place()


## The screen without the camera hole and round corners of a phone.
static func area_of(node: Node) -> Rect2:
	var full := node.get_viewport().get_visible_rect()
	if not OS.has_feature("mobile"):
		return full
	var safe := Rect2(DisplayServer.get_display_safe_area())
	safe.position -= Vector2(DisplayServer.window_get_position())
	var part := (node.get_viewport().get_final_transform().affine_inverse() * safe).intersection(full)
	return part if part.size.x > full.size.x * 0.6 and part.size.y > full.size.y * 0.6 else full


func _place() -> void:
	_let_go()
	var area := area_of(self)
	for id in buttons:
		var s := Controls.spot(id, area)
		buttons[id].put(s["at"], s["r"])
		buttons[id].modulate.a = Controls.button_alpha
		buttons[id].queue_redraw()
	_home = buttons["stick"].position


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_let_go()


## Forgets every finger, so nothing keeps walking behind a menu.
func _let_go() -> void:
	for finger in fingers.keys():
		_release(finger)
	if _running:
		_run(false)


func _process(_delta: float) -> void:
	var player: Node = world.player
	var on: bool = Controls.touch and not player.input_locked
	if visible and not on:
		_let_go()
	visible = on
	if on:
		_show_what_fits(player)


func _show_what_fits(player: Node) -> void:
	var building: bool = player.builder.active
	var target: Node3D = player.builder.target()
	var hammer := Inventory.has("hammer")
	var word: String = target.prompt().get_slice(" ", 0) if target != null and target.has_method("prompt") else ""
	for id in buttons:
		var page: String = Controls.BUTTONS[id]["page"]
		var fits := page == "both" or (page == "build") == building
		match id:
			"interact":
				fits = fits and not word.is_empty()
				if word != "" and buttons[id].caption != word:
					buttons[id].caption = word
					buttons[id].queue_redraw()
			"upgrade_build":
				fits = fits and hammer and target != null and (target.has_method("set_tier") or target is Fixture and target.health < target.max_health)
			"demolish":
				fits = fits and hammer and target != null
			"open_map":
				fits = fits and Inventory.has("map")
			"pieces":
				fits = fits and player.hand() == "building_plan"
			"attack":
				var held: Texture2D = null if building else ItemIcons.item(player.hand() if not player.hand().is_empty() else "stone")
				var verb := "ضع" if building else ("استخدم" if player.is_usable(player.hand()) else "ضرب")
				if buttons[id].picture != held or buttons[id].caption != verb:
					buttons[id].picture = held
					buttons[id].caption = verb
					buttons[id].queue_redraw()
		if buttons[id].visible and not fits and id in fingers.values():
			_release(fingers.find_key(id))
		buttons[id].visible = fits


# --- fingers ---

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			_press(event.index, event.position)
		else:
			_release(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_drag(event)
		get_viewport().set_input_as_handled()


func _press(finger: int, at: Vector2) -> void:
	_release(finger)
	var builder: Node = world.player.builder
	if builder.wheel.visible:
		builder.wheel.touch(at)
		builder.close_wheel()
		fingers[finger] = "belt"
		return
	for id in buttons:
		if id != "stick" and buttons[id].covers(at) and not id in fingers.values():
			fingers[finger] = id
			_button_down(id)
			return
	var slot: int = world.get_node("HUD").belt_at(at)
	if slot >= 0:
		fingers[finger] = "belt"
		world.player.press_slot(slot)
	elif not "stick" in fingers.values() and _in_stick_zone(at):
		fingers[finger] = "stick"
		var r: float = buttons["stick"].radius
		buttons["stick"].position = Controls.keep_inside(at, r, area_of(self))  # it comes to the thumb
		_push_stick(at)
	else:
		fingers[finger] = "look"


## The side of the screen the stick lives on, below the top row.
func _in_stick_zone(at: Vector2) -> bool:
	var full := get_viewport().get_visible_rect().size
	var side := at.x < full.x * 0.4 if _home.x < full.x * 0.5 else at.x > full.x * 0.6
	return side and at.y > full.y * 0.25


func _drag(event: InputEventScreenDrag) -> void:
	match fingers.get(event.index, ""):
		"stick":
			_push_stick(event.position)
		"look", "attack":
			world.player.turn_view(event.relative * LOOK * Controls.touch_speed)


func _push_stick(at: Vector2) -> void:
	var stick: TouchButton = buttons["stick"]
	stick.knob = (at - stick.position).limit_length(stick.radius)
	stick.queue_redraw()
	var push := stick.knob / stick.radius
	world.player.stick = push if push.length() > 0.15 else Vector2.ZERO


func _release(finger: int) -> void:
	if not fingers.has(finger):
		return
	var id: String = fingers[finger]
	fingers.erase(finger)
	if id == "stick":
		buttons[id].knob = Vector2.ZERO
		buttons[id].position = _home
		buttons[id].queue_redraw()
		world.player.stick = Vector2.ZERO
		_run(false)
	elif buttons.has(id):
		_button_up(id)


func _button_down(id: String) -> void:
	if id == "sprint":
		_run(not _running)
		return
	if id == "pieces":
		world.player.builder.open_wheel()
		return
	buttons[id].down = true
	buttons[id].queue_redraw()
	if id == "attack" and Controls.vibrate:
		Input.vibrate_handheld(25)
	_send(_action(id), true)


func _button_up(id: String) -> void:
	if id in ["sprint", "pieces"]:
		return
	buttons[id].down = false
	buttons[id].queue_redraw()
	_send(_action(id), false)


static func _action(id: String) -> String:
	return {"pause": "ui_cancel", "build_exit": "build_open"}.get(id, id)


static func _send(action: String, down: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	Input.parse_input_event(event)


## One touch keeps running, until the next touch or until the thumb leaves the stick.
func _run(on: bool) -> void:
	_running = on
	if on:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")
	buttons["sprint"].down = on
	buttons["sprint"].queue_redraw()
