extends Control
## Main menu: continue the saved game or start a new one.

const WORLD_SCENE := "res://scenes/world/world.tscn"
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
	var save := SaveSystem.read(save_key)
	_has_save = not save.is_empty()
	continue_button.visible = _has_save
	continue_button.pressed.connect(_on_continue_pressed)
	start_button.pressed.connect(_on_start_pressed)
	if _has_save:
		continue_button.text = "CONTINUE — DAY %d" % int(save["world"]["day"])
		start_button.text = "NEW GAME"
		continue_button.grab_focus()
	else:
		start_button.grab_focus()
	match SaveSystem.last_read_status:
		SaveSystem.STATUS_CORRUPT:
			status.text = "The saved game is damaged and cannot be opened."
			_has_save = true  # still ask before it is replaced
		SaveSystem.STATUS_FUTURE:
			status.text = "The saved game is from a newer version. Please update the game."
			_has_save = true


func _on_continue_pressed() -> void:
	World.continue_saved = true
	get_tree().change_scene_to_file(WORLD_SCENE)


## A saved game is only replaced after a second press.
func _on_start_pressed() -> void:
	if _has_save and not _sure:
		_sure = true
		start_button.text = "REALLY START OVER?"
		status.text = "This deletes your saved game."
		return
	SaveSystem.erase(save_key)
	World.continue_saved = false
	get_tree().change_scene_to_file(WORLD_SCENE)
