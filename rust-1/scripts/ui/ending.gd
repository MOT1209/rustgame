extends CanvasLayer
## The end of the story. The player may stay on the island afterwards.

const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const FADE := 1.5

@onready var world: Node3D = get_parent()


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var all := Control.new()
	all.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(all)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.07, 0.12, 0.88)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	all.add_child(shade)
	var middle := UiKit.anchor(all, 0.5, 0.5)
	UiKit.label(middle, "وصلت النجدة!", Rect2(-400, -210, 800, 90), 56, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER, true, 12)
	UiKit.label(middle, "سمعت سفينة قريبة نداءك من برج الراديو.\nلقد نجوت من الجزيرة.", Rect2(-400, -90, 800, 90), 24)
	UiKit.label(middle, tr("الأيام التي نجوتها: %d") % world.day, Rect2(-400, 24, 800, 40), 22, UiKit.GOOD, HORIZONTAL_ALIGNMENT_CENTER, true)
	UiKit.button(middle, Rect2(10, 110, 300, 64), UiKit.style(UiKit.ACCENT, 16), _stay, "ابقَ على الجزيرة", 24, UiKit.INK)
	UiKit.button(middle, Rect2(-310, 110, 300, 64), UiKit.style(Color(1, 1, 1, 0.14), 16), _leave, "القائمة الرئيسية", 22)
	all.modulate.a = 0.0
	create_tween().tween_property(all, "modulate:a", 1.0, FADE)


func _stay() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()


func _leave() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)
