extends CanvasLayer
## Esc: pauses the game. Continue, or save and go back to the main menu.

const ControlsMenu := preload("res://scripts/ui/controls_menu.gd")
const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"

var _status: Label
var _resume: Button


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.06, 0.09, 0.62)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	var title := Label.new()
	title.text = "إيقاف مؤقت"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)
	_resume = _button(box, "متابعة", close)
	_button(box, "خصّص تحكمك", func() -> void: ControlsMenu.open_in(self))
	_button(box, "الإعدادات", func() -> void: add_child(SettingsMenu.new()))
	_button(box, "حفظ وخروج إلى القائمة", _on_quit)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)


func _button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(340, 52)
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if visible:
			close()
		else:
			open()


func open() -> void:
	visible = true
	_status.text = ""
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume.grab_focus()


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_quit() -> void:
	if not get_parent().save_game():
		_status.text = "تعذّر الحفظ. ما زلت داخل اللعبة."
		return
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)
