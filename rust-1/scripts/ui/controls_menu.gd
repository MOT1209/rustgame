extends CanvasLayer
## «خصّص تحكمك»: the keys of the computer, the buttons of the phone, and the
## screen where the phone buttons are moved. Opened from both menus.

const SIZE := Vector2(1080, 640)
const TABS := {"keys": "الكمبيوتر", "phone": "الهاتف", "sound": "الصوت"}

var tab := "keys"
## The action that waits for its new key, or "".
var waiting := ""
var editing := false
var note := ""

var _root: Control
# the editor
var _page := "play"
var _picked := ""
var _draft: Dictionary = {}
var _shown: Dictionary = {}  # id -> TouchButton
var _grip := Vector2.ZERO
var _dragging := false
var _before := Vector3.ZERO


static func open_in(parent: Node) -> CanvasLayer:
	var menu: CanvasLayer = load("res://scripts/ui/controls_menu.gd").new()
	parent.add_child(menu)
	return menu


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	tab = "phone" if Controls.touch else "keys"
	get_viewport().size_changed.connect(_draw)
	_draw()


func close() -> void:
	Controls.save_file()
	Controls.changed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not waiting.is_empty():
		_listen(event)
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if editing:
			_leave_editor(false)
		else:
			close()
	elif editing:
		_edit_input(event)


# --- drawing ---

func _draw() -> void:
	UiKit.clear(self)
	_shown = {}
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.05, 0.08, 0.96 if editing else 0.80)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	if editing:
		_draw_editor()
		return
	_root = UiKit.panel(UiKit.anchor(self, 0.5, 0.5), Rect2(-SIZE * 0.5, SIZE), UiKit.style(UiKit.PANEL, 20, UiKit.LINE, 2))
	UiKit.label(_root, "خصّص تحكمك", Rect2(740, 14, 310, 54), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	UiKit.button(_root, Rect2(20, 16, 110, 50), UiKit.style(UiKit.ACCENT, 14), close, "تم", 20, UiKit.INK)
	var i := 0
	for id in TABS:
		var on: bool = id == tab
		UiKit.button(_root, Rect2(540 - i * 180, 16, 170, 50), UiKit.style(Color(1, 1, 1, 0.14 if on else 0.04), 14,
				UiKit.ACCENT if on else Color.TRANSPARENT, 2), _on_tab.bind(id), TABS[id], 18, Color.WHITE if on else UiKit.SOFT)
		i += 1
	if tab == "keys":
		_draw_keys()
	elif tab == "sound":
		_slider("الأصوات", 150, "sound", 0.0, 1.0)
		_slider("الموسيقى", 230, "music", 0.0, 1.0)
	else:
		_draw_phone()


func _on_tab(id: String) -> void:
	tab = id
	waiting = ""
	note = ""
	_draw()


func _draw_keys() -> void:
	var ids: Array = Controls.ACTIONS.keys()
	var rows := ceili(ids.size() / 2.0)
	for i in ids.size():
		var id: String = ids[i]
		var x := 548.0 if i < rows else 20.0
		var y := 82.0 + (i % rows) * minf(49.0, 444.0 / rows)
		UiKit.panel(_root, Rect2(x, y, 512, 41), UiKit.style(Color(1, 1, 1, 0.05), 10))
		UiKit.label(_root, Controls.ACTIONS[id], Rect2(x + 236, y, 262, 41), 18, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
		var on := id == waiting
		UiKit.button(_root, Rect2(x + 6, y + 3, 224, 35), UiKit.style(UiKit.ACCENT if on else Color(1, 1, 1, 0.13), 9),
				_on_key_pressed.bind(id), "اضغط الزر الجديد" if on else Controls.key_name(id), 16, UiKit.INK if on else Color.WHITE)
	_slider("سرعة الفأرة", 530, "mouse_speed", 0.3, 2.5)
	UiKit.button(_root, Rect2(20, 584, 240, 44), UiKit.style(Color(1, 1, 1, 0.12), 12), _on_reset_keys, "الأزرار الأصلية", 17)
	UiKit.label(_root, note if not note.is_empty() else "انقر على زر لتغييره. Esc يلغي.", Rect2(280, 584, 780, 44), 17,
			UiKit.ACCENT if not note.is_empty() else UiKit.SOFT, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_phone() -> void:
	_slider("حجم الأزرار", 96, "button_size", Controls.MIN_SCALE, 1.4)
	_slider("وضوح الأزرار", 164, "button_alpha", 0.2, 1.0)
	_slider("سرعة النظر", 232, "touch_speed", 0.3, 2.5)
	_switch("وضع اليد اليسرى", 310, Controls.left_handed, func() -> void: Controls.set_left_handed(not Controls.left_handed))
	_switch("اهتزاز عند الضرب", 372, Controls.vibrate, func() -> void: Controls.vibrate = not Controls.vibrate)
	UiKit.button(_root, Rect2(550, 456, 500, 76), UiKit.style(UiKit.ACCENT, 16), _open_editor, "رتّب أزرارك", 26, UiKit.INK)
	UiKit.button(_root, Rect2(30, 456, 500, 76), UiKit.style(Color(1, 1, 1, 0.12), 16), _on_reset_phone, "الترتيب الأصلي", 22)
	UiKit.label(_root, note if not note.is_empty() else "«رتّب أزرارك»: اسحب كل زر إلى المكان الذي يريحك، وكبّره أو صغّره.",
			Rect2(30, 556, 1020, 50), 18, UiKit.ACCENT if not note.is_empty() else UiKit.SOFT)


func _slider(text: String, y: float, setting: String, low: float, high: float) -> void:
	UiKit.label(_root, text, Rect2(790, y, 260, 46), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	var value := UiKit.label(_root, "", Rect2(20, y, 100, 46), 18, UiKit.SOFT)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = 0.05
	s.position = Vector2(130, y)
	s.size = Vector2(640, 46)
	s.focus_mode = Control.FOCUS_NONE
	s.add_theme_stylebox_override("slider", _bar(Color(1, 1, 1, 0.20)))
	s.add_theme_stylebox_override("grabber_area", _bar(UiKit.ACCENT))
	s.add_theme_stylebox_override("grabber_area_highlight", _bar(UiKit.ACCENT))
	for picture in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(picture, _knob())
	_root.add_child(s)
	var show_value := func(v: float) -> void: value.text = "%d%%" % roundi(v * 100)
	s.value_changed.connect(func(v: float) -> void:
		Controls.set(setting, v)
		show_value.call(v))
	s.set_value_no_signal(Controls.get(setting))
	show_value.call(s.value)


## A round white handle, big enough for a thumb.
static func _knob() -> Texture2D:
	var shape := Gradient.new()
	shape.offsets = [0.0, 0.92, 1.0]
	shape.colors = [Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)]
	var knob := GradientTexture2D.new()
	knob.gradient = shape
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(0.5, 0.5)
	knob.fill_to = Vector2(1.0, 0.5)
	knob.width = 36
	knob.height = 36
	return knob


static func _bar(color: Color) -> StyleBoxFlat:
	var box := UiKit.style(color, 6)
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box


func _switch(text: String, y: float, on: bool, action: Callable) -> void:
	UiKit.label(_root, text, Rect2(650, y, 400, 48), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	var b := UiKit.button(_root, Rect2(130, y + 2, 92, 44), UiKit.style(Color(0.25, 0.62, 0.35) if on else Color(1, 1, 1, 0.18), 22),
			func() -> void:
				action.call()
				_draw())
	UiKit.panel(b, Rect2(4 if on else 52, 4, 36, 36), UiKit.style(Color.WHITE, 18))
	UiKit.label(_root, "يعمل" if on else "متوقف", Rect2(230, y, 90, 48), 17, UiKit.SOFT)


# --- keys ---

func _on_key_pressed(id: String) -> void:
	waiting = id
	note = ""
	_draw()


func _listen(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton) or not event.pressed or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.button_index >= MOUSE_BUTTON_WHEEL_UP and event.button_index <= MOUSE_BUTTON_WHEEL_RIGHT:
		return
	var action := waiting
	waiting = ""
	if event is InputEventKey and KEY_ESCAPE in [event.keycode, event.physical_keycode]:
		note = ""
	else:
		var clean: InputEvent = Controls.usable(event)
		if clean == null:
			note = "الأرقام من 1 إلى 9 محجوزة للشريط السفلي. اختر زرًا آخر."
		else:
			var other: String = Controls.rebind(action, clean)
			note = "تم." if other.is_empty() else "تم التبديل مع «%s»، وزره الآن %s." % [Controls.ACTIONS[other], Controls.key_name(other)]
	_draw.call_deferred()


func _on_reset_keys() -> void:
	Controls.reset_keys()
	note = "رجعت الأزرار الأصلية."
	_draw()


func _on_reset_phone() -> void:
	Controls.reset_touch()
	note = "رجع الترتيب الأصلي."
	_draw()


# --- the editor: «رتّب أزرارك» ---

func _open_editor() -> void:
	editing = true
	_draft = Controls.layout.duplicate()
	_picked = ""
	_dragging = false
	note = ""
	_draw()


func _leave_editor(keep: bool) -> void:
	editing = false
	_dragging = false
	if not keep:
		Controls.layout = _draft
	Controls.save_file()
	Controls.changed.emit()
	note = "حُفظ ترتيبك." if keep else ""
	_draw()


func _area() -> Rect2:
	return preload("res://scripts/ui/touch_controls.gd").area_of(self)


func _draw_editor() -> void:
	var box := UiKit.panel(UiKit.anchor(self, 0.5, 0.5), Rect2(-300, -190, 600, 236), UiKit.style(UiKit.PANEL, 18, UiKit.LINE, 2))
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.label(box, "رتّب أزرارك", Rect2(380, 8, 200, 48), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	var pages := {"play": "أثناء اللعب", "build": "أثناء البناء"}
	var i := 0
	for id in pages:
		var on: bool = id == _page
		UiKit.button(box, Rect2(200 - i * 180, 12, 170, 44), UiKit.style(Color(1, 1, 1, 0.16 if on else 0.05), 12,
				UiKit.ACCENT if on else Color.TRANSPARENT, 2), _on_page.bind(id), pages[id], 17)
		i += 1
	var text := note
	if text.is_empty():
		text = "اسحب أي زر إلى مكانه الجديد" if _picked.is_empty() else "الزر المختار: %s" % Controls.BUTTONS[_picked]["name"]
	UiKit.label(box, text, Rect2(16, 62, 568, 44), 18, UiKit.BAD if not note.is_empty() else UiKit.SOFT)
	var plain := UiKit.style(Color(1, 1, 1, 0.13), 12)
	UiKit.button(box, Rect2(306, 110, 278, 50), plain, _resize.bind(0.1), "تكبير", 19)
	UiKit.button(box, Rect2(16, 110, 278, 50), plain, _resize.bind(-0.1), "تصغير", 19)
	UiKit.button(box, Rect2(404, 172, 180, 52), UiKit.style(UiKit.ACCENT, 12), _leave_editor.bind(true), "حفظ", 20, UiKit.INK)
	UiKit.button(box, Rect2(210, 172, 180, 52), plain, _on_original, "الأصلي", 18)
	UiKit.button(box, Rect2(16, 172, 180, 52), plain, _leave_editor.bind(false), "إلغاء", 18)
	for id in Controls.BUTTONS:
		if Controls.BUTTONS[id]["page"] in ["both", _page]:
			var b := TouchButton.make(self, id)
			if id == "attack":
				b.caption = "ضع" if _page == "build" else "ضرب"
				b.picture = null if _page == "build" else ItemIcons.item("stone_hatchet")
			_shown[id] = b
	_place_shown()


func _place_shown() -> void:
	for id in _shown:
		var s := Controls.spot(id, _area())
		_shown[id].put(s["at"], s["r"])
		_shown[id].marked = id == _picked
		_shown[id].modulate.a = maxf(Controls.button_alpha, 0.6)
		_shown[id].queue_redraw()


func _on_page(id: String) -> void:
	_page = id
	_picked = ""
	note = ""
	_draw()


func _on_original() -> void:
	Controls.layout = {}
	_picked = ""
	note = ""
	_draw()


## Mouse and finger arrive here as the same mouse events.
func _edit_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			for id in _shown:
				if _shown[id].covers(event.position):
					_grab(id, event.position)
					get_viewport().set_input_as_handled()
					return
		elif _dragging:
			_drop()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _dragging:
		var b: TouchButton = _shown[_picked]
		_store(_picked, Controls.keep_inside(event.position + _grip, b.radius, _area()))
		_place_shown()
		get_viewport().set_input_as_handled()


func _grab(id: String, at: Vector2) -> void:
	_picked = id
	_dragging = true
	note = ""
	_before = _now(id)
	_grip = _shown[id].position - at
	_place_shown()


## A button that would cover another one goes back to where it was.
func _drop() -> void:
	_dragging = false
	var other := _covered(_picked)
	if not other.is_empty():
		Controls.layout[_picked] = _before
		note = "هذا المكان مشغول بزر «%s»" % Controls.BUTTONS[other]["name"]
	_draw()


## The place of a button as it is stored: parts of the screen and its own scale.
func _now(id: String) -> Vector3:
	var area := _area()
	var part: Vector2 = (Controls.spot(id, area)["at"] - area.position) / area.size
	return Vector3(part.x, part.y, Controls.layout.get(id, Vector3(0, 0, 1)).z)


func _store(id: String, at: Vector2) -> void:
	var area := _area()
	var part := (at - area.position) / area.size
	Controls.layout[id] = Vector3(part.x, part.y, Controls.layout.get(id, Vector3(0, 0, 1)).z)


## Another button of the same moment that this one would cover, or "".
func _covered(id: String) -> String:
	var mine := Controls.spot(id, _area())
	var page: String = Controls.BUTTONS[id]["page"]
	for other in Controls.BUTTONS:
		var its: String = Controls.BUTTONS[other]["page"]
		if other == id or (its != page and its != "both" and page != "both"):
			continue
		var s := Controls.spot(other, _area())
		if s["at"].distance_to(mine["at"]) < (s["r"] + mine["r"]) * 0.95:
			return other
	return ""


func _resize(step: float) -> void:
	if _picked.is_empty():
		note = "المس زرًا أولًا"
		_draw()
		return
	note = ""
	_before = _now(_picked)
	Controls.layout[_picked] = Vector3(_before.x, _before.y, clampf(_before.z + step, Controls.MIN_SCALE, Controls.MAX_SCALE))
	var other := _covered(_picked)
	if not other.is_empty() and step > 0.0:
		Controls.layout[_picked] = _before
		note = "لا يوجد مكان بجانب زر «%s»" % Controls.BUTTONS[other]["name"]
	_draw()
