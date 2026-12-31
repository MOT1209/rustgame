extends CanvasLayer
## The bag (E), crafting (C) and storage. The world keeps running behind it.

const Crafting := preload("res://scripts/core/crafting.gd")
const Items := preload("res://scripts/core/items.gd")

const TABS := [["all", "الكل"], ["tools", "أدوات"], ["weapons", "أسلحة"], ["build", "بناء"], ["care", "طب ونجاة"]]
## recipe id -> tab, in the order they are shown.
const RECIPES := {
	"stone_axe": "tools", "stone_pickaxe": "tools", "hammer": "tools", "torch": "tools", "building_plan": "tools",
	"campfire": "care", "wooden_door": "build", "wooden_box": "build", "bandage": "care", "syringe": "care",
	"spear": "weapons", "bow": "weapons", "machete": "weapons", "furnace": "build", "lock": "build",
}
## These have no use in the game yet, so nobody should pay for them.
const SOON := ["spear", "bow", "machete", "furnace", "lock"]
const SIZE := Vector2(1100, 610)

var mode := ""  # "", "bag", "craft" or "storage"
var recipe := "stone_axe"
var amount := 1
## The running craft: {id, left, time, count}; {} = idle.
var job: Dictionary = {}

var _tab := "all"
var _picked := ""
var _box: Node3D
var _root: Control
var _shade: ColorRect
var _progress: Panel
var _job_tag: Label
var _dirty := false

@onready var world: Node3D = get_parent()


func _ready() -> void:
	layer = 3
	_shade = ColorRect.new()
	_shade.color = Color(0.04, 0.05, 0.08, 0.45)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.visible = false
	add_child(_shade)
	_root = UiKit.anchor(self, 0.5, 0.5)
	_job_tag = UiKit.label(UiKit.anchor(self, 1.0, 0.0), "", Rect2(-330, 48, 314, 30), 15, UiKit.ACCENT,
			HORIZONTAL_ALIGNMENT_RIGHT, true, 7)
	var move_tag := func() -> void: _job_tag.get_parent().offset_top = 84.0 if Controls.touch else 0.0
	Controls.changed.connect(move_tag)
	move_tag.call()
	Inventory.changed.connect(func() -> void: _dirty = true)
	GameEvents.storage_opened.connect(_on_storage_opened)


func _process(delta: float) -> void:
	_run_job(delta)
	if mode == "storage" and (not is_instance_valid(_box) or _box.is_queued_for_deletion()
			or _box.global_position.distance_to(world.player.global_position) > 7.0):
		close()
	if _dirty and not mode.is_empty():
		_draw()
	_dirty = false


# --- opening and closing ---

func _input(event: InputEvent) -> void:
	# Before the pause menu: Esc closes this screen first.
	if not mode.is_empty() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _unhandled_input(event: InputEvent) -> void:
	for pair in [["inventory", "bag"], ["craft_menu", "craft"]]:
		if event.is_action_pressed(pair[0]):
			get_viewport().set_input_as_handled()
			if mode == pair[1] or mode == "storage":
				close()
			else:
				open(pair[1])
			return
	if mode == "storage" and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		close()


func open(what: String) -> void:
	mode = what
	amount = 1
	_picked = ""
	_shade.visible = true
	if world.player.builder.active:
		world.player.builder.stop()
	world.player.input_locked = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_draw()


func close() -> void:
	mode = ""
	_box = null
	_shade.visible = false
	UiKit.clear(_root)
	_progress = null
	world.player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_storage_opened(node: Node3D) -> void:
	if node.is_inside_tree() and world.is_ancestor_of(node):
		_box = node
		open("storage")


# --- drawing ---

func _draw() -> void:
	UiKit.clear(_root)
	_progress = null
	var at := -SIZE * 0.5
	var frame := UiKit.panel(_root, Rect2(at, SIZE), UiKit.style(UiKit.PANEL, 16, UiKit.LINE, 2))
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.button(frame, Rect2(8, 8, 66, 58), UiKit.style(Color(1, 1, 1, 0.10), 14), close, "×", 28)
	if mode == "storage":
		UiKit.label(frame, _box.title(), Rect2(80, 14, 420, 46), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
		UiKit.label(frame, "الحقيبة", Rect2(840, 14, 236, 46), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	else:
		for i in 2:
			var id: String = ["craft", "bag"][i]
			var on := id == mode
			UiKit.button(frame, Rect2(930 - i * 160, 14, 150, 46), UiKit.style(Color(1, 1, 1, 0.10 if on else 0.0), 12),
					open.bind(id), ["التصنيع", "الحقيبة"][i], 24 if on else 19, Color.WHITE if on else UiKit.SOFT)
	match mode:
		"craft":
			_draw_crafting(frame)
		"bag":
			_draw_bag(frame)
			_draw_item(frame)
		"storage":
			_draw_bag(frame)
			_draw_storage(frame)


func _card(parent: Node, r: Rect2, on: bool, action: Callable) -> Button:
	return UiKit.button(parent, r, UiKit.style(Color(UiKit.ACCENT, 0.20), 12, UiKit.ACCENT, 3) if on
			else UiKit.style(Color(1, 1, 1, 0.07), 12, Color(1, 1, 1, 0.08), 1), action)


func _draw_crafting(frame: Control) -> void:
	for i in TABS.size():
		var on: bool = TABS[i][0] == _tab
		UiKit.button(frame, Rect2(660 - i * 98, 20, 90, 34), UiKit.style(UiKit.ACCENT if on else Color(1, 1, 1, 0.08), 17),
				_on_tab.bind(TABS[i][0]), TABS[i][1], 14, UiKit.INK if on else UiKit.SOFT)
	var i := 0
	for id in RECIPES:
		if _tab != "all" and RECIPES[id] != _tab:
			continue
		var ready := Crafting.can_craft(Crafting.get_recipe(id), Inventory)
		var soon: bool = id in SOON
		var item := _result_of(id)
		var card := _card(frame, Rect2(1082 - 134 * (i % 5 + 1), 72 + 176 * (i / 5), 124, 166), id == recipe, _on_recipe.bind(id))
		UiKit.icon(card, ItemIcons.item(item), Rect2(12, 4, 100, 100), soon or not ready)
		UiKit.label(card, Texts.item(item), Rect2(0, 102, 124, 26), 15, Color.WHITE if ready and not soon else UiKit.SOFT,
				HORIZONTAL_ALIGNMENT_CENTER, true)
		UiKit.label(card, "قريبًا" if soon else ("جاهز للصنع" if ready else "مواد ناقصة"), Rect2(0, 130, 124, 24), 12,
				UiKit.SOFT if soon else (UiKit.GOOD if ready else UiKit.BAD))
		i += 1
	_draw_recipe(frame)


func _draw_recipe(frame: Control) -> void:
	var item := _result_of(recipe)
	var data := Crafting.get_recipe(recipe)
	var side := UiKit.panel(frame, Rect2(16, 72, 374, 520), UiKit.style(Color(1, 1, 1, 0.05), 14))
	UiKit.icon(side, ItemIcons.item(item), Rect2(92, 8, 190, 190))
	UiKit.label(side, Texts.item(item), Rect2(16, 200, 342, 40), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	UiKit.label(side, Texts.ABOUT.get(item, ""), Rect2(16, 240, 342, 28), 14, UiKit.SOFT)
	var needed := Crafting.ingredients_of(data)
	var y := 280
	for id in needed:
		var row := UiKit.panel(side, Rect2(16, y, 342, 42), UiKit.style(Color(1, 1, 1, 0.06), 10))
		var want: int = needed[id] * amount
		UiKit.icon(row, ItemIcons.item(id), Rect2(298, 3, 36, 36))
		UiKit.label(row, Texts.item(id), Rect2(150, 0, 142, 42), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
		UiKit.label(row, "%d / %d" % [Inventory.count(id), want], Rect2(12, 0, 130, 42), 16,
				UiKit.GOOD if Inventory.count(id) >= want else UiKit.BAD, HORIZONTAL_ALIGNMENT_LEFT, true
				).text_direction = Control.TEXT_DIRECTION_LTR
		y += 48
	if recipe in SOON:
		UiKit.label(side, "سيصبح مفيدًا في تحديث قادم", Rect2(16, 446, 342, 58), 16, UiKit.SOFT)
		return
	if not job.is_empty():
		var bar := UiKit.button(side, Rect2(16, 446, 342, 58), UiKit.style(Color(1, 1, 1, 0.10), 14), _cancel_job)
		_progress = UiKit.panel(bar, Rect2(0, 0, 1, 58), UiKit.style(Color(UiKit.ACCENT, 0.75), 14))
		UiKit.label(bar, "يُصنع: %s — انقر للإلغاء" % Texts.item(_result_of(job["id"])), Rect2(0, 0, 342, 58), 16,
				Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
		return
	UiKit.label(side, "وقت الصنع: %d ث" % (int(data.get("craftTime", 1)) * amount), Rect2(16, 414, 342, 26), 14, UiKit.SOFT)
	var able := Crafting.can_craft(data, Inventory, amount)
	var make := UiKit.button(side, Rect2(16, 446, 200, 58), UiKit.style(UiKit.ACCENT if able else Color(1, 1, 1, 0.12), 14),
			start_job, "اصنع", 24, UiKit.INK if able else UiKit.SOFT)
	make.disabled = not able
	UiKit.button(side, Rect2(318, 454, 40, 42), UiKit.style(Color(1, 1, 1, 0.10), 10), _on_amount.bind(1), "+", 20)
	UiKit.label(side, str(amount), Rect2(274, 454, 40, 42), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	UiKit.button(side, Rect2(230, 454, 40, 42), UiKit.style(Color(1, 1, 1, 0.10), 10), _on_amount.bind(-1), "−", 20)


func _draw_bag(frame: Control) -> void:
	var items := Inventory.list_items()
	for i in Inventory.capacity:
		var r := Rect2(1082 - 112 * (i % 6 + 1), 72 + 104 * (i / 6), 104, 97)
		if i >= items.size():
			UiKit.panel(frame, r, UiKit.style(Color(1, 1, 1, 0.03), 12, Color(1, 1, 1, 0.05), 1))
			continue
		var id: String = items[i]["id"]
		_item_card(frame, r, id, items[i]["count"], id == _picked and mode == "bag", _on_bag_card.bind(id))


func _item_card(parent: Node, r: Rect2, id: String, count: int, on: bool, action: Callable) -> void:
	var card := _card(parent, r, on, action)
	UiKit.icon(card, ItemIcons.item(id), Rect2((r.size.x - 62) * 0.5, 2, 62, 62))
	UiKit.label(card, Texts.item(id), Rect2(0, 66, r.size.x, 26), 13)
	UiKit.label(card, str(count), Rect2(6, 2, 50, 22), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, true, 5)


func _draw_item(frame: Control) -> void:
	var side := UiKit.panel(frame, Rect2(16, 72, 374, 520), UiKit.style(Color(1, 1, 1, 0.05), 14))
	if _picked.is_empty() or not Inventory.has(_picked):
		UiKit.label(side, "اختر غرضًا من الحقيبة", Rect2(16, 230, 342, 40), 17, UiKit.SOFT)
		return
	UiKit.icon(side, ItemIcons.item(_picked), Rect2(92, 20, 190, 190))
	UiKit.label(side, Texts.item(_picked), Rect2(16, 220, 342, 40), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	UiKit.label(side, "العدد: %d" % Inventory.count(_picked), Rect2(16, 260, 342, 28), 16, UiKit.SOFT)
	UiKit.label(side, Texts.ABOUT.get(_picked, ""), Rect2(16, 292, 342, 28), 14, UiKit.SOFT)
	var text := ""
	if world.player.Builder.FREE.has(_picked):
		text = "ضعه في العالم"
	elif _picked == "syringe" or not Items.get_food_def(_picked).is_empty():
		text = "استخدم"
	if not text.is_empty():
		UiKit.button(side, Rect2(87, 446, 200, 58), UiKit.style(UiKit.ACCENT, 14), use_picked, text, 22, UiKit.INK)


func _draw_storage(frame: Control) -> void:
	var side := UiKit.panel(frame, Rect2(16, 72, 374, 520), UiKit.style(Color(1, 1, 1, 0.05), 14))
	side.mouse_filter = Control.MOUSE_FILTER_PASS
	var items: Array = _box.storage.to_array()
	for i in _box.storage.max_slots:
		var r := Rect2(358 - 116 * (i % 3 + 1), 14 + 102 * (i / 3), 108, 96)
		if i >= items.size():
			UiKit.panel(side, r, UiKit.style(Color(1, 1, 1, 0.03), 12, Color(1, 1, 1, 0.05), 1))
		else:
			_item_card(side, r, items[i]["id"], items[i]["count"], false, take_out.bind(items[i]["id"]))
	var note := "انقر على غرض لنقله"
	if _box.has_method("piece_id"):
		var need: Dictionary = world.upkeep_of(_box)
		note = "تحمي حتى 25 مترًا حولها\nالصيانة كل يوم: %s" % ("مجانية" if need.is_empty() else Texts.cost(need))
	UiKit.label(side, note, Rect2(10, 430, 354, 76), 15, UiKit.SOFT)


# --- clicks ---

func _on_tab(id: String) -> void:
	_tab = id
	_draw()


func _on_recipe(id: String) -> void:
	recipe = id
	amount = 1
	_draw()


func _on_amount(step: int) -> void:
	amount = clampi(amount + step, 1, 20)
	_draw()


func _on_bag_card(id: String) -> void:
	if mode == "storage":
		put_in(id)
	else:
		_picked = id
		_draw()


func put_in(id: String) -> void:
	if Inventory.move_to(_box.storage, id) == 0:
		GameEvents.show_message("لا يوجد مكان في الداخل")
	_draw()


func take_out(id: String) -> void:
	if Inventory.move_from(_box.storage, id) == 0:
		GameEvents.show_message("الحقيبة ممتلئة!")
	_draw()


func use_picked() -> void:
	var id := _picked
	if world.player.Builder.FREE.has(id):
		close()
		world.player.builder.start(id, true)
	else:
		world.player.use_item(id)
		_draw()


# --- crafting takes time ---

static func _result_of(id: String) -> String:
	return Crafting.get_recipe(id)["result"]["itemId"]


func start_job() -> bool:
	var data := Crafting.get_recipe(recipe)
	if not job.is_empty() or recipe in SOON or not Crafting.can_craft(data, Inventory, amount):
		return false
	var time := maxf(0.1, float(data.get("craftTime", 1)))
	job = {"id": recipe, "left": time, "time": time, "count": amount}
	_dirty = true
	return true


func _cancel_job() -> void:
	job = {}
	_dirty = true


## One piece after the other. The materials are taken when a piece is ready,
## so a cancelled craft (or a closed game) costs nothing.
func _run_job(delta: float) -> void:
	if job.is_empty():
		_job_tag.text = ""
		return
	job["left"] -= delta
	if job["left"] <= 0.0:
		var result := Inventory.craft(job["id"])
		if not result["ok"]:
			job = {}
			return
		GameEvents.show_message("تم صنع: %s" % Texts.item(_result_of(job["id"])))
		job["count"] -= 1
		job["left"] = job["time"]
		if job["count"] <= 0:
			job = {}
			_dirty = true
			return
	if _progress:
		_progress.size.x = 342.0 * (1.0 - job["left"] / job["time"])
	_job_tag.visible = mode.is_empty()
	_job_tag.text = "يُصنع: %s ×%d — %d ث" % [Texts.item(_result_of(job["id"])), job["count"], ceili(job["left"])]
