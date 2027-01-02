extends Node
## The player's own controls: keys and mouse, and where the phone buttons are.
## Kept in their own file, so a new game or a deleted save never resets them.

signal changed

const FILE := "user://controls.cfg"

## action -> name, in the order of the settings screen. The first keys are in project.godot.
const ACTIONS := {
	"move_forward": "إلى الأمام", "move_back": "إلى الخلف", "move_right": "إلى اليمين", "move_left": "إلى اليسار",
	"jump": "قفز", "sprint": "جري", "attack": "ضرب واستخدام ووضع", "interact": "تفاعل وقطع البناء", "toggle_camera": "تغيير الكاميرا",
	"inventory": "الحقيبة", "craft_menu": "التصنيع", "build_open": "مخطط البناء", "turn_piece": "تدوير القطعة",
	"upgrade_build": "ترقية وإصلاح", "demolish": "هدم", "eat_food": "أكل", "drink_water": "شرب", "heal": "علاج", "open_map": "الخريطة",
}
## The gamepad. It always works beside the keys and is not changed by them.
const PAD_BUTTONS := {
	"jump": JOY_BUTTON_A, "interact": JOY_BUTTON_X, "turn_piece": JOY_BUTTON_Y, "build_open": JOY_BUTTON_Y,
	"inventory": JOY_BUTTON_B, "craft_menu": JOY_BUTTON_BACK, "sprint": JOY_BUTTON_LEFT_STICK, "toggle_camera": JOY_BUTTON_RIGHT_STICK,
	"ui_cancel": JOY_BUTTON_START, "upgrade_build": JOY_BUTTON_DPAD_UP, "demolish": JOY_BUTTON_DPAD_DOWN,
	"heal": JOY_BUTTON_DPAD_LEFT, "open_map": JOY_BUTTON_DPAD_RIGHT,
}
const PAD_AXES := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_forward": [JOY_AXIS_LEFT_Y, -1.0], "move_back": [JOY_AXIS_LEFT_Y, 1.0],
	"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"attack": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
}
const PadCursor := preload("res://scripts/ui/pad_cursor.gd")
const MOUSE := {MOUSE_BUTTON_LEFT: "الفأرة: الأيسر", MOUSE_BUTTON_RIGHT: "الفأرة: الأيمن", MOUSE_BUTTON_MIDDLE: "الفأرة: الأوسط",
		MOUSE_BUTTON_XBUTTON1: "الفأرة: الجانبي 1", MOUSE_BUTTON_XBUTTON2: "الفأرة: الجانبي 2"}

## The phone buttons. at: distance from the corner (or edge) in "from"; r: radius.
## page: shown while playing, while building, or both.
const BUTTONS := {
	"stick": {"name": "عصا المشي", "from": Vector2(0, 1), "at": Vector2(200, -190), "r": 112.0, "page": "both"},
	"sprint": {"name": "جري", "from": Vector2(0, 1), "at": Vector2(200, -366), "r": 42.0, "page": "both"},
	"attack": {"name": "ضرب", "from": Vector2(1, 1), "at": Vector2(-160, -145), "r": 78.0, "page": "both"},
	"jump": {"name": "قفز", "from": Vector2(1, 1), "at": Vector2(-80, -300), "r": 52.0, "page": "both"},
	"interact": {"name": "تفاعل", "from": Vector2(1, 1), "at": Vector2(-315, -118), "r": 54.0, "page": "play"},
	"upgrade_build": {"name": "ترقية", "from": Vector2(1, 1), "at": Vector2(-205, -297), "r": 50.0, "page": "play"},
	"demolish": {"name": "هدم", "from": Vector2(1, 1), "at": Vector2(-322, -246), "r": 48.0, "page": "play"},
	"turn_piece": {"name": "تدوير", "from": Vector2(1, 1), "at": Vector2(-315, -118), "r": 50.0, "page": "build"},
	"pieces": {"name": "القطع", "from": Vector2(1, 1), "at": Vector2(-328, -246), "r": 54.0, "page": "build"},
	"build_exit": {"name": "خروج", "from": Vector2(1, 1), "at": Vector2(-205, -297), "r": 50.0, "page": "build"},
	"pause": {"name": "قائمة", "from": Vector2(1, 0), "at": Vector2(-72, 54), "r": 40.0, "page": "both"},
	"inventory": {"name": "حقيبة", "from": Vector2(1, 0), "at": Vector2(-166, 54), "r": 40.0, "page": "both"},
	"craft_menu": {"name": "تصنيع", "from": Vector2(1, 0), "at": Vector2(-260, 54), "r": 40.0, "page": "both"},
	"build_open": {"name": "بناء", "from": Vector2(1, 0), "at": Vector2(-354, 54), "r": 40.0, "page": "play"},
	"open_map": {"name": "خريطة", "from": Vector2(1, 0), "at": Vector2(-448, 54), "r": 40.0, "page": "play"},
}
const MIN_SCALE := 0.7
const MAX_SCALE := 1.6

## Tests point this at their own file.
var path := FILE
## True while the player uses a touch screen.
var touch := false
var mouse_speed := 1.0
var touch_speed := 1.0
var button_size := 1.0
var button_alpha := 0.75
var left_handed := false
var vibrate := true
## button id -> Vector3(x and y as a part of the screen, own scale). Only what the player moved.
var layout: Dictionary = {}

var _first: Dictionary = {}  # action -> the event it starts with


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action in ACTIONS:
		_first[action] = InputMap.action_get_events(action)[0]
	for action in ["look_left", "look_right", "look_up", "look_down"]:
		InputMap.add_action(action, 0.15)
	for action in PAD_BUTTONS.keys() + PAD_AXES.keys():
		_add_pad(action)
	add_child(PadCursor.new())
	touch = _is_phone()
	load_file()
	if _is_phone():
		# Phone screens have far more pixels than a phone can draw smoothly in 3D.
		# The buttons and texts stay sharp.
		var size := DisplayServer.screen_get_size()
		get_viewport().scaling_3d_scale = clampf(800.0 / mini(size.x, size.y), 0.5, 1.0)


## The back button of a phone does what Esc does; in the main menu it leaves the game.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("_on_start_pressed") and scene.find_children("*", "CanvasLayer", false, false).is_empty():
		get_tree().quit()
		return
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = "ui_cancel"
		event.pressed = down
		Input.parse_input_event(event)


static func _is_phone() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


## A finger brings the phone buttons, a real key or mouse button hides them again.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and not touch:
		touch = true
		changed.emit()
	elif touch and not _is_phone() and event.device != InputEvent.DEVICE_ID_EMULATION \
			and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.pressed:
		touch = false
		changed.emit()


static func _add_pad(action: String) -> void:
	if PAD_BUTTONS.has(action):
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = PAD_BUTTONS[action]
		InputMap.action_add_event(action, button)
	if PAD_AXES.has(action):
		var stick := InputEventJoypadMotion.new()
		stick.device = -1
		stick.axis = PAD_AXES[action][0]
		stick.axis_value = PAD_AXES[action][1]
		InputMap.action_add_event(action, stick)


# --- keys ---

func event_of(action: String) -> InputEvent:
	return InputMap.action_get_events(action)[0]


## "E", "Space", "الفأرة: الأيمن"
func key_name(action: String) -> String:
	return name_of(event_of(action))


static func name_of(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		return TranslationServer.translate(MOUSE[event.button_index])
	var code: Key = event.physical_keycode
	# The letter printed on this keyboard (Y and Z are swapped on a German one).
	var printed := OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(code)) \
			if not DisplayServer.get_name() in ["headless", "web"] else ""
	return printed if not printed.is_empty() else OS.get_keycode_string(code)


## How a message names a control: the phone button or the key.
func hint(action: String) -> String:
	return "«%s»" % tr(BUTTONS[action]["name"]) if touch and BUTTONS.has(action) else key_name(action)


## A clean event for a key or mouse button, or null when it can not be used.
static func usable(event: InputEvent) -> InputEvent:
	if event is InputEventKey:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code in [KEY_NONE, KEY_ESCAPE] or (code >= KEY_1 and code <= KEY_9):
			return null
		return _key(code)
	if event is InputEventMouseButton and MOUSE.has(event.button_index):
		return _mouse(event.button_index)
	return null


static func _key(code: Key) -> InputEvent:
	var e := InputEventKey.new()
	e.device = -1
	e.physical_keycode = code
	return e


static func _mouse(button: MouseButton) -> InputEvent:
	var e := InputEventMouseButton.new()
	e.device = -1
	e.button_index = button
	return e


static func _same(a: InputEvent, b: InputEvent) -> bool:
	return _write(a) == _write(b)


## Gives the action a new key. When another action has it, the two swap, so
## nothing is ever left without a key. Returns that other action, or "".
func rebind(action: String, event: InputEvent) -> String:
	var old := event_of(action)
	var other := ""
	for id in ACTIONS:
		if id != action and _same(event_of(id), event):
			other = id
	_set_event(action, event)
	if not other.is_empty():
		_set_event(other, old)
	save_file()
	changed.emit()
	return other


func _set_event(action: String, event: InputEvent) -> void:
	Input.action_release(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, event)
	_add_pad(action)


func reset_keys() -> void:
	for action in ACTIONS:
		_set_event(action, _first[action])
	mouse_speed = 1.0
	save_file()
	changed.emit()


# --- phone buttons ---

## Where a button is: {at: middle in pixels, r: radius}.
func spot(id: String, area: Rect2) -> Dictionary:
	var b: Dictionary = BUTTONS[id]
	var saved: Vector3 = layout.get(id, Vector3(-1, -1, 1))
	var r: float = b["r"] * button_size * saved.z
	var at := area.position + Vector2(saved.x, saved.y) * area.size
	if saved.x < 0.0:
		var from: Vector2 = b["from"]
		# Bigger buttons also need more room between them.
		var off: Vector2 = b["at"] * lerpf(1.0, button_size, 0.85)
		if left_handed and b["from"].y > 0.5:
			from.x = 1.0 - from.x
			off.x = -off.x
		at = area.position + from * area.size + off
	return {"at": keep_inside(at, r, area), "r": r}


static func keep_inside(at: Vector2, r: float, area: Rect2) -> Vector2:
	return at.clamp(area.position + Vector2(r, r), area.end - Vector2(r, r))


func set_left_handed(on: bool) -> void:
	if on == left_handed:
		return
	left_handed = on
	for id in layout:
		if BUTTONS[id]["from"].y > 0.5 and layout[id].x >= 0.0:
			layout[id].x = 1.0 - layout[id].x


func reset_touch() -> void:
	layout = {}
	button_size = 1.0
	button_alpha = 0.75
	touch_speed = 1.0
	left_handed = false
	vibrate = true
	save_file()
	changed.emit()


# --- the file ---

static func _write(event: InputEvent) -> String:
	return "mouse:%d" % event.button_index if event is InputEventMouseButton else "key:%d" % event.physical_keycode


static func _read(text: String) -> InputEvent:
	var parts := text.split(":")
	if parts.size() != 2 or not parts[1].is_valid_int():
		return null
	return usable(_mouse(int(parts[1]) as MouseButton) if parts[0] == "mouse" else _key(int(parts[1]) as Key))


func save_file() -> void:
	var file := ConfigFile.new()
	for action in ACTIONS:
		file.set_value("keys", action, _write(event_of(action)))
	for entry in ["mouse_speed", "touch_speed", "button_size", "button_alpha", "left_handed", "vibrate", "layout"]:
		file.set_value("settings", entry, get(entry))
	if file.save(path) != OK:
		push_warning("the controls could not be saved")


func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	# A damaged file must not leave two actions on one key, or one without any.
	var events := {}
	var used := {}
	for action in ACTIONS:
		var event := _read(str(file.get_value("keys", action, "")))
		if event == null:
			event = _first[action]
		events[action] = event
		used[_write(event)] = true
	if used.size() == ACTIONS.size():
		for action in events:
			_set_event(action, events[action])
	mouse_speed = _number(file, "mouse_speed", 0.3, 3.0)
	touch_speed = _number(file, "touch_speed", 0.3, 3.0)
	button_size = _number(file, "button_size", MIN_SCALE, 1.4)
	button_alpha = _number(file, "button_alpha", 0.2, 1.0)
	left_handed = file.get_value("settings", "left_handed", false) == true
	vibrate = file.get_value("settings", "vibrate", true) == true
	layout = {}
	var saved = file.get_value("settings", "layout", {})
	if saved is Dictionary:
		for id in saved:
			if BUTTONS.has(id) and saved[id] is Vector3 and saved[id].is_finite():
				var v: Vector3 = saved[id]
				layout[id] = Vector3(minf(v.x, 1.0), minf(v.y, 1.0), clampf(v.z, MIN_SCALE, MAX_SCALE))
	changed.emit()


func _number(file: ConfigFile, entry: String, low: float, high: float) -> float:
	var v = file.get_value("settings", entry, get(entry))
	return clampf(v, low, high) if (v is float or v is int) and is_finite(v) else get(entry)
