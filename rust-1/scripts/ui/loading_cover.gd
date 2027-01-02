extends CanvasLayer
## "Preparing the island": hides the menu while the island loads, and then the
## first pictures of the island, in which hand and buttons are not in place yet.

const UNTIL_READY := 4

## Goes away after so many frames; 0 stays until its scene ends.
var frames := 0


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color(UiKit.PANEL, 1.0)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	UiKit.label(UiKit.anchor(self, 0.5, 0.5), "نجهّز الجزيرة…", Rect2(-300, -40, 600, 80), 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	set_process(frames > 0)


func _process(_delta: float) -> void:
	frames -= 1
	if frames <= 0:
		queue_free()
