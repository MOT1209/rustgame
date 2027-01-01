extends CanvasLayer
## «من أنت؟»: how the survivor of a new game looks.

const Survivor := preload("res://scripts/player/survivor.gd")
const SIZE := Vector2(900, 600)

signal chosen(look: Dictionary)

var look: Dictionary = Survivor.FIRST_LOOK.duplicate()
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
	Portrait.make(frame, Rect2(34, 34, 340, 532), look, [], "")
	_row(frame, 96, "الجسم", [["رجل", not look["woman"], _pick.bind("woman", false)], ["امرأة", look["woman"], _pick.bind("woman", true)]])
	_colors(frame, 196, "البشرة", "skin", Survivor.SKINS)
	_colors(frame, 296, "الشعر", "hair", Survivor.HAIRS)
	if not look["woman"]:
		_row(frame, 396, "اللحية", [["مع لحية", look["beard"], _pick.bind("beard", true)], ["بلا لحية", not look["beard"], _pick.bind("beard", false)]])
	UiKit.button(frame, Rect2(410, 510, 320, 66), UiKit.style(UiKit.ACCENT, 16), func() -> void: chosen.emit(look), "ابدأ", 28, UiKit.INK)
	UiKit.button(frame, Rect2(746, 510, 130, 66), UiKit.style(Color(1, 1, 1, 0.12), 16), queue_free, "رجوع", 20)


func _pick(key: String, value: Variant) -> void:
	look[key] = value
	_draw()


func _row(frame: Control, y: float, text: String, options: Array) -> void:
	UiKit.label(frame, text, Rect2(700, y, 176, 30), 19, UiKit.SOFT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	for i in options.size():
		UiKit.button(frame, Rect2(650 - i * 240, y + 34, 226, 50), UiKit.style(Color(UiKit.ACCENT, 0.25) if options[i][1] else Color(1, 1, 1, 0.08), 12,
				UiKit.ACCENT if options[i][1] else Color.TRANSPARENT, 3), options[i][2], options[i][0], 20)


func _colors(frame: Control, y: float, text: String, key: String, colors: Array) -> void:
	UiKit.label(frame, text, Rect2(700, y, 176, 30), 19, UiKit.SOFT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	for i in colors.size():
		UiKit.button(frame, Rect2(776 - i * 116, y + 34, 100, 50), UiKit.style(colors[i], 12, Color.WHITE if look[key] == i else Color(0, 0, 0, 0.4), 4), _pick.bind(key, i))
