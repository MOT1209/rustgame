extends CanvasLayer
## Talking to the trader: his deals on the right, his job on the left.

const SIZE := Vector2(1060, 600)

var _root: Control

@onready var world: Node3D = get_parent()


func _ready() -> void:
	layer = 3
	world.player.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Inventory.changed.connect(_draw)
	_draw()


func close() -> void:
	world.player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact") or event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()
		close()


func _draw() -> void:
	UiKit.clear(self)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.05, 0.08, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_root = UiKit.panel(UiKit.anchor(self, 0.5, 0.5), Rect2(-SIZE * 0.5, SIZE), UiKit.style(UiKit.PANEL, 16, UiKit.LINE, 2))
	UiKit.button(_root, Rect2(8, 8, 66, 58), UiKit.style(Color(1, 1, 1, 0.10), 14), close, "×", 28)
	UiKit.label(_root, "التاجر", Rect2(760, 14, 276, 46), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	for i in Trade.DEALS.size():
		_draw_deal(i, Rect2(1044 - (i % 2 + 1) * 330, 78 + (i / 2) * 84, 320, 76))
	_draw_job()


func _draw_deal(i: int, r: Rect2) -> void:
	var deal: Array = Trade.DEALS[i]
	var can := Trade.can(deal, Inventory.bag())
	var card := UiKit.button(_root, r, UiKit.style(Color(1, 1, 1, 0.09 if can else 0.04), 12), _on_deal.bind(i))
	card.disabled = not can
	_draw_side(card, deal[1], Rect2(160, 0, 156, 76), Color.WHITE if can else UiKit.SOFT)
	UiKit.label(card, "←", Rect2(140, 0, 40, 76), 22, UiKit.ACCENT)
	_draw_side(card, deal[0], Rect2(4, 0, 146, 76), UiKit.GOOD if can else UiKit.BAD)


func _draw_side(card: Control, items: Dictionary, r: Rect2, color: Color) -> void:
	for id in items:
		UiKit.icon(card, ItemIcons.item(id), Rect2(r.end.x - 62, 8, 58, 58), false)
		UiKit.label(card, "%d\n%s" % [items[id], Texts.item(id)], Rect2(r.position.x, 0, r.size.x - 62, 76), 14, color).add_theme_constant_override("line_spacing", -8)


func _on_deal(i: int) -> void:
	var deal: Array = Trade.DEALS[i]
	if not Trade.can(deal, Inventory.bag()):
		return
	for id in deal[0]:
		Inventory.consume(id, deal[0][id])
	for id in deal[1]:
		Inventory.add(id, deal[1][id])
	Sound.play("pickup")


# --- the job ---

func _draw_job() -> void:
	var journal: Journal = world.story.journal
	var side := UiKit.panel(_root, Rect2(16, 78, 356, 496), UiKit.style(Color(1, 1, 1, 0.05), 14))
	UiKit.icon(side, ItemIcons.person("trader"), Rect2(98, 8, 160, 160))
	var job := journal.current_job()
	if job.is_empty():
		_wrapped(side, "شكرًا لك! لم يبقَ عندي عمل. أصلح البرج وعد إلى أهلك.", 190, 120, 19, Color.WHITE)
		return
	UiKit.label(side, "مهمة من التاجر", Rect2(16, 174, 324, 30), 17, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_wrapped(side, job["text"], 208, 60, 19, Color.WHITE)
	UiKit.label(side, tr("المكافأة: %s") % Texts.cost(job["reward"]), Rect2(16, 276, 324, 40), 16, UiKit.GOOD)
	if journal.job_taken:
		UiKit.label(side, "%d / %d" % [journal.job_count, job["need"]], Rect2(16, 330, 324, 50), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	if not journal.job_taken:
		UiKit.button(side, Rect2(16, 424, 324, 58), UiKit.style(UiKit.ACCENT, 14), _on_take, "اقبل المهمة", 22, UiKit.INK)
	elif journal.job_ready():
		UiKit.button(side, Rect2(16, 424, 324, 58), UiKit.style(UiKit.GOOD, 14), _on_reward, "خذ المكافأة", 22, UiKit.INK)


func _wrapped(side: Control, text: String, y: float, tall: float, size: int, color: Color) -> void:
	var l := UiKit.label(side, text, Rect2(16, y, 324, tall), size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _on_take() -> void:
	world.story.journal.take_job()
	_draw()


func _on_reward() -> void:
	var reward: Dictionary = world.story.journal.finish_job()
	for id in reward:
		var left: int = reward[id] - Inventory.add_up_to(id, reward[id])
		if left > 0:
			world.add_structure("Bag", world.player.global_position, 0.0, {"items": [{"id": id, "count": left}]})
	Sound.play("goal")
	_draw()
