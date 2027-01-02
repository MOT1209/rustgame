extends CanvasLayer
## «Who are you?»: how the survivor of a new game looks.

const SIZE := Vector2(900, 600)
const PLAIN := Color(1, 1, 1, 0.08)

signal chosen(look: Dictionary)

var look: Dictionary = Looks.FIRST.duplicate()

var _root: Control


func _ready() -> void:
	layer = 15
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.05, 0.08, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_root = UiKit.anchor(self, 0.5, 0.5)
	_draw()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _draw() -> void:
	UiKit.clear(_root)
	var frame := UiKit.panel(_root, Rect2(-SIZE * 0.5, SIZE), UiKit.style(UiKit.PANEL, 20, UiKit.LINE, 2))
	UiKit.label(frame, "من أنت؟", Rect2(420, 18, 450, 60), 34, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	UiKit.panel(frame, Rect2(24, 24, 360, 552), UiKit.style(Color(1, 1, 1, 0.06), 16))
	Portrait.make(frame, Rect2(34, 34, 340, 532), look)
	_words(frame, 96, "الجسم", "woman", {"رجل": false, "امرأة": true})
	_colors(frame, 196, "البشرة", "skin", Looks.SKINS)
	_colors(frame, 296, "الشعر", "hair", Looks.HAIRS)
	if not look["woman"]:
		_words(frame, 396, "اللحية", "beard", {"مع لحية": true, "بلا لحية": false})
	UiKit.button(frame, Rect2(410, 510, 320, 66), UiKit.style(UiKit.ACCENT, 16), _start, "ابدأ", 28, UiKit.INK)
	UiKit.button(frame, Rect2(746, 510, 130, 66), UiKit.style(Color(1, 1, 1, 0.12), 16), queue_free, "رجوع", 20)


func _start() -> void:
	chosen.emit(look)


func _pick(key: String, value: Variant) -> void:
	look[key] = value
	_draw()


func _title(frame: Control, y: float, text: String) -> void:
	UiKit.label(frame, text, Rect2(676, y, 200, 30), 19, UiKit.SOFT, HORIZONTAL_ALIGNMENT_RIGHT, true)


## options: text -> value.
func _words(frame: Control, y: float, title: String, key: String, options: Dictionary) -> void:
	_title(frame, y, title)
	for i in options.size():
		var text: String = options.keys()[i]
		var on: bool = look[key] == options[text]
		var box := UiKit.style(Color(UiKit.ACCENT, 0.25) if on else PLAIN, 12, UiKit.ACCENT if on else Color.TRANSPARENT, 3)
		UiKit.button(frame, Rect2(650 - i * 240, y + 34, 226, 50), box, _pick.bind(key, options[text]), text, 20)


func _colors(frame: Control, y: float, title: String, key: String, colors: Array) -> void:
	_title(frame, y, title)
	for i in colors.size():
		var box := UiKit.style(colors[i], 12, Color.WHITE if look[key] == i else Color(0, 0, 0, 0.4), 4)
		UiKit.button(frame, Rect2(776 - i * 116, y + 34, 100, 50), box, _pick.bind(key, i))
