extends CanvasLayer
## Sound, picture and language. Opened from both menus.

const SIZE := Vector2(760, 470)
const QUALITY := {"low": "خفيفة وسريعة", "medium": "متوسطة", "high": "عالية"}

var _root: Control


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_draw()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _draw() -> void:
	UiKit.clear(self)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.05, 0.08, 0.80)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_root = UiKit.panel(UiKit.anchor(self, 0.5, 0.5), Rect2(-SIZE * 0.5, SIZE), UiKit.style(UiKit.PANEL, 20, UiKit.LINE, 2))
	UiKit.label(_root, "الإعدادات", Rect2(430, 14, 300, 54), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	UiKit.button(_root, Rect2(20, 16, 110, 50), UiKit.style(UiKit.ACCENT, 14), queue_free, "تم", 20, UiKit.INK)
	_slider("الأصوات", 96, "sound")
	_slider("الموسيقى", 164, "music")
	_choice("جودة الصورة", 246, "quality", QUALITY)
	_choice("اللغة / Language", 326, "language", Settings.LANGUAGES)
	UiKit.label(_root, "إذا كانت اللعبة بطيئة فاختر الصورة الخفيفة.", Rect2(20, 406, 720, 40), 16, UiKit.SOFT)


func _row(text: String, y: float) -> void:
	UiKit.panel(_root, Rect2(20, y, 720, 58), UiKit.style(Color(1, 1, 1, 0.05), 12))
	UiKit.label(_root, text, Rect2(520, y, 204, 58), 19, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)


func _slider(text: String, y: float, entry: String) -> void:
	_row(text, y)
	var slider := HSlider.new()
	slider.position = Vector2(40, y + 14)
	slider.size = Vector2(460, 30)
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Settings.get(entry)
	slider.value_changed.connect(func(value: float) -> void: Settings.put(entry, value))
	slider.drag_ended.connect(func(_changed: bool) -> void: Sound.play("pickup"))
	_root.add_child(slider)


func _choice(text: String, y: float, entry: String, options: Dictionary) -> void:
	_row(text, y)
	var wide := 480.0 / options.size()
	var i := 0
	for id in options:
		var on: bool = Settings.get(entry) == id
		UiKit.button(_root, Rect2(30 + i * wide, y + 7, wide - 8, 44), UiKit.style(UiKit.ACCENT if on else Color(1, 1, 1, 0.12), 12),
				_on_choice.bind(entry, id), options[id], 17, UiKit.INK if on else Color.WHITE)
		i += 1


func _on_choice(entry: String, id: String) -> void:
	Settings.put(entry, id)
	_draw()
