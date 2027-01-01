extends Control
## Main menu: continue the saved game or start a new one.

const WORLD_SCENE := "res://scenes/world/world.tscn"
const ControlsMenu := preload("res://scripts/ui/controls_menu.gd")
const LookMenu := preload("res://scripts/ui/look_menu.gd")
const World := preload("res://scripts/world/world.gd")

## Tests point this at their own file.
@export var save_key := SurvivalConfig.SAVE_KEY

var _has_save := false
var _sure := false

@onready var continue_button: Button = %ContinueButton
@onready var start_button: Button = %StartButton
@onready var status: Label = %SaveStatus


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.loop("music", 0.5, "Music")
	var save := SaveSystem.read(save_key)
	_has_save = not save.is_empty()
	continue_button.visible = _has_save
	continue_button.pressed.connect(_on_continue_pressed)
	start_button.pressed.connect(_on_start_pressed)
	%ControlsButton.pressed.connect(func() -> void: ControlsMenu.open_in(self))
	Controls.changed.connect(_write_hints)
	_write_hints()
	if _has_save:
		continue_button.text = "متابعة — اليوم %d" % int(save["world"]["day"])
		start_button.text = "لعبة جديدة"
		continue_button.grab_focus()
	else:
		start_button.grab_focus()
	match SaveSystem.last_read_status:
		SaveSystem.STATUS_CORRUPT:
			status.text = "ملف الحفظ تالف ولا يمكن فتحه."
			_has_save = true  # still ask before it is replaced
		SaveSystem.STATUS_FUTURE:
			status.text = "الحفظ من نسخة أحدث. حدّث اللعبة أولًا."
			_has_save = true


## The most important keys, as the player has set them.
func _write_hints() -> void:
	var k := func(action: String) -> String: return Controls.key_name(action)
	%Hints.visible = not Controls.touch
	%Hints.text = "%s ركض   %s قفز   %s ضرب   %s تفاعل\n%s تصنيع   %s حقيبة   %s بناء   %s كاميرا" % [
			k.call("sprint"), k.call("jump"), k.call("attack"), k.call("interact"),
			k.call("craft_menu"), k.call("inventory"), k.call("build_open"), k.call("toggle_camera")]


func _on_continue_pressed() -> void:
	World.continue_saved = true
	get_tree().change_scene_to_file(WORLD_SCENE)


## A saved game is only replaced after a second press.
func _on_start_pressed() -> void:
	if _has_save and not _sure:
		_sure = true
		start_button.text = "هل تبدأ من جديد فعلًا؟"
		status.text = "سيُحذف حفظك الحالي."
		return
	var menu := LookMenu.new()
	menu.chosen.connect(_begin)
	add_child(menu)


func _begin(look: Dictionary) -> void:
	SaveSystem.erase(save_key)
	World.continue_saved = false
	World.new_look = look
	get_tree().change_scene_to_file(WORLD_SCENE)
