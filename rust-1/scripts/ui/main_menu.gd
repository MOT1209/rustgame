extends Control
## Main menu: three saves, continue or start a new game, how hard it is,
## and who the player wants to be.

const WORLD_SCENE := "res://scenes/world/world.tscn"
const ControlsMenu := preload("res://scripts/ui/controls_menu.gd")
const SettingsMenu := preload("res://scripts/ui/settings_menu.gd")
const World := preload("res://scripts/world/world.gd")
const LookMenu := preload("res://scripts/ui/look_menu.gd")
const SLOTS := 3
const TALL := 84.0  # the big buttons; as wide as a thumb on a phone
const ROW := 74.0

## Tests point this at their own file. The first save has this name, the others _2 and _3.
@export var save_key := SurvivalConfig.SAVE_KEY

var slot := 0
var difficulty := "normal"

var _has_save := false
var _sure := false

@onready var continue_button: Button = %ContinueButton
@onready var start_button: Button = %StartButton
@onready var status: Label = %SaveStatus


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sound.silence()
	Sound.background("music_day", 0.5)
	continue_button.pressed.connect(_on_continue_pressed)
	start_button.pressed.connect(_on_start_pressed)
	%ControlsButton.pressed.connect(func() -> void: ControlsMenu.open_in(self))
	%SettingsButton.pressed.connect(func() -> void: add_child(SettingsMenu.new()))
	%LanguageButton.pressed.connect(func() -> void: Settings.put("language", "en" if Settings.language == "ar" else "ar"))
	_paint(continue_button, UiKit.GOOD)
	for button: Button in [start_button, %ControlsButton, %SettingsButton, %LanguageButton]:
		_paint(button, UiKit.PANEL)
	for button: Button in [continue_button, start_button]:
		button.custom_minimum_size.y = TALL
	%ControlsButton.custom_minimum_size.y = ROW
	Controls.changed.connect(_write_hints)
	Settings.changed.connect(_refresh)
	_write_hints()
	_choose_slot(_last_used_slot())


func key_of(number: int) -> String:
	return save_key if number == 0 else "%s_%d" % [save_key, number + 1]


func _last_used_slot() -> int:
	var best := 0
	var newest := -1.0
	for i in SLOTS:
		var save := SaveSystem.read(key_of(i))
		if not save.is_empty() and float(save.get("timestamp", 0)) > newest:
			newest = float(save.get("timestamp", 0))
			best = i
	return best


func _choose_slot(number: int) -> void:
	slot = number
	_sure = false
	_refresh()
	(continue_button if _has_save and continue_button.visible else start_button).grab_focus()


## Shows the chosen save.
func _refresh() -> void:
	var save := SaveSystem.read(key_of(slot))
	_has_save = not save.is_empty()
	status.text = ""
	match SaveSystem.last_read_status:
		SaveSystem.STATUS_CORRUPT:
			status.text = "ملف الحفظ تالف ولا يمكن فتحه."
			_has_save = true  # still ask before it is replaced
		SaveSystem.STATUS_FUTURE:
			status.text = "الحفظ من نسخة أحدث. حدّث اللعبة أولًا."
			_has_save = true
	continue_button.visible = not save.is_empty()
	if not save.is_empty():
		continue_button.text = tr("متابعة — اليوم %d") % int(save["world"]["day"])
	start_button.text = "لعبة جديدة" if _has_save else "ابدأ اللعب"
	_fill_row(%Slots, range(SLOTS), slot, func(i: int) -> String: return tr("الحفظ %d") % (i + 1), _choose_slot)
	_fill_row(%Difficulty, Creatures.DIFFICULTY.keys(), difficulty,
			func(id: String) -> String: return Creatures.DIFFICULTY[id]["name"], _on_difficulty)
	%LanguageButton.text = "English" if Settings.language == "ar" else "العربية"


static func _paint(button: Button, color: Color) -> void:
	var box := UiKit.style(color, 12, Color(1, 1, 1, 0.18), 1)
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	var bright := box.duplicate()
	bright.bg_color = color.lightened(0.15)
	for state in ["normal", "pressed"]:
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override("hover", bright)
	button.add_theme_font_override("font", UiKit.BOLD)
	if color != UiKit.PANEL:
		for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			button.add_theme_color_override(state, UiKit.INK)


## A row of buttons of which one is chosen.
func _fill_row(row: HBoxContainer, options: Array, chosen: Variant, text: Callable, action: Callable) -> void:
	UiKit.clear(row)
	for option in options:
		var button := Button.new()
		button.text = text.call(option)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_paint(button, UiKit.ACCENT if option == chosen else UiKit.PANEL)
		button.add_theme_font_size_override("font_size", 19)
		button.custom_minimum_size.y = ROW
		button.pressed.connect(action.bind(option))
		row.add_child(button)


func _on_difficulty(id: String) -> void:
	difficulty = id
	_refresh()


## The most important keys, as the player has set them.
func _write_hints() -> void:
	var k := func(action: String) -> String: return Controls.key_name(action)
	%Hints.visible = not Controls.touch
	%Hints.text = tr("%s ركض   %s قفز   %s ضرب   %s تفاعل\n%s تصنيع   %s حقيبة   %s بناء   %s كاميرا") % [
			k.call("sprint"), k.call("jump"), k.call("attack"), k.call("interact"),
			k.call("craft_menu"), k.call("inventory"), k.call("build_open"), k.call("toggle_camera")]


func _on_continue_pressed() -> void:
	_enter(true)


## A saved game is only replaced after a second press.
func _on_start_pressed() -> void:
	if _has_save and not _sure:
		_sure = true
		start_button.text = "هل تبدأ من جديد فعلًا؟"
		status.text = "سيُحذف حفظك الحالي."
		return
	var who := LookMenu.new()
	who.chosen.connect(_start_new)
	add_child(who)


func _start_new(look: Dictionary) -> void:
	World.chosen_look = look
	World.chosen_seed = World.Terrain.random_seed([Story.START, Story.WRECK])
	SaveSystem.erase(key_of(slot))
	_enter(false)


func _enter(continued: bool) -> void:
	World.continue_saved = continued
	World.chosen_key = key_of(slot)
	World.chosen_difficulty = difficulty
	Sound.silence()
	get_tree().change_scene_to_file(WORLD_SCENE)
