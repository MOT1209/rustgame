extends CanvasLayer
## The bag (E), crafting (C) and storage. The world keeps running behind it.

const TouchControls := preload("res://scripts/ui/touch_controls.gd")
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
# a phone gets a bigger screen with fewer cards, which scrolls
var _big := false
var _size := SIZE
var _side_width := 374.0
var _scroll: ScrollContainer
var _scrolled: Dictionary = {}  # page -> how far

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
	_scroll = null
	_progress = null
	world.player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_storage_opened(node: Node3D) -> void:
	if node.is_inside_tree() and world.is_ancestor_of(node):
		_box = node
		open("storage")


# --- drawing ---

func _draw() -> void:
	if _scroll != null:
		_scrolled[_scroll.get_meta("page")] = _scroll.scroll_vertical
	UiKit.clear(_root)
	_progress = null
	_scroll = null
	_big = Controls.touch
	_size = SIZE
	var middle := Vector2.ZERO
	if _big:
		# As large as the phone allows.
		var area := TouchControls.area_of(self)
		_size = Vector2(clampf(area.size.x - 30.0, 1000.0, 1500.0), minf(area.size.y - 20.0, 760.0))
		middle = area.get_center() - get_viewport().get_visible_rect().get_center()
	_side_width = 414.0 if _big else 374.0
	var right := _size.x
	var frame := UiKit.panel(_root, Rect2(middle - _size * 0.5, _size), UiKit.style(UiKit.PANEL, 16, UiKit.LINE, 2))
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.button(frame, Rect2(8, 8, 66, 58), UiKit.style(Color(1, 1, 1, 0.10), 14), close, "×", 28)
	if mode == "storage":
		UiKit.label(frame, _box.title(), Rect2(80, 14, _side_width - 60, 46), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
		UiKit.label(frame, "الحقيبة", Rect2(right - 260, 14, 236, 46), 28, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	else:
		for i in 2:
			var id: String = ["craft", "bag"][i]
			var on := id == mode
			UiKit.button(frame, Rect2(right - 170 - i * 160, 12, 150, 50), UiKit.style(Color(1, 1, 1, 0.10 if on else 0.0), 12),
					open.bind(id), ["التصنيع", "الحقيبة"][i], 26 if on else 21, Color.WHITE if on else UiKit.SOFT)
	match mode:
		"craft":
			_draw_crafting(frame)
		"bag":
			_draw_bag(frame)
			_draw_item(frame)
		"storage":
			_draw_bag(frame)
			_draw_storage(frame)


## Text sizes: small text grows the most on a phone.
func _f(points: int) -> int:
	return points if not _big else roundi(points * (1.36 if points < 18 else 1.1))


func _card(parent: Node, r: Rect2, on: bool, action: Callable) -> Button:
	var card := UiKit.button(parent, r, UiKit.style(Color(UiKit.ACCENT, 0.20), 12, UiKit.ACCENT, 3) if on
			else UiKit.style(Color(1, 1, 1, 0.07), 12, Color(1, 1, 1, 0.08), 1), action)
	card.mouse_filter = Control.MOUSE_FILTER_PASS  # a finger can scroll from on top of a card
	return card


## The part right of the side panel. On a phone it scrolls with the finger.
func _cards_area(frame: Control, page: String, tall: float) -> Control:
	var from := _side_width + 32.0
	var r := Rect2(from, 74, _size.x - from - 14.0, _size.y - 88.0)
	var inside := Control.new()
	inside.mouse_filter = Control.MOUSE_FILTER_PASS
	inside.custom_minimum_size = Vector2(r.size.x, tall)
	if not _big:
		inside.position = r.position
		inside.size = r.size
		frame.add_child(inside)
		return inside
	_scroll = ScrollContainer.new()
	_scroll.position = r.position
	_scroll.size = r.size
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.set_meta("page", page)
	_scroll.add_child(inside)
	frame.add_child(_scroll)
	_scroll.set_deferred("scroll_vertical", _scrolled.get(page, 0))
	return inside


## Card number i, from right to left.
static func _slot(i: int, columns: int, wide: float, card: Vector2, gap: float) -> Rect2:
	return Rect2(wide - (card.x + gap) * (i % columns + 1) + gap, (card.y + gap) * (i / columns), card.x, card.y)


func _draw_crafting(frame: Control) -> void:
	var tab := Vector2(108, 46) if _big else Vector2(90, 34)
	for i in TABS.size():
		var on: bool = TABS[i][0] == _tab
		UiKit.button(frame, Rect2(Vector2(_size.x - 350 - tab.x - i * (tab.x + 8), 37 - tab.y * 0.5), tab),
				UiKit.style(UiKit.ACCENT if on else Color(1, 1, 1, 0.08), int(tab.y * 0.5)),
				_on_tab.bind(TABS[i][0]), TABS[i][1], _f(14), UiKit.INK if on else UiKit.SOFT)
	var ids := RECIPES.keys().filter(func(id: String) -> bool: return _tab == "all" or RECIPES[id] == _tab)
	var columns := 4 if _big else 5
	var wide := _size.x - _side_width - 46.0
	var size := Vector2((wide + 10.0) / columns - 10.0, 204.0 if _big else 166.0)
	var area := _cards_area(frame, "craft " + _tab, ceili(ids.size() / float(columns)) * (size.y + 10.0))
	for i in ids.size():
		var id: String = ids[i]
		var ready := Crafting.can_craft(Crafting.get_recipe(id), Inventory)
		var soon: bool = id in SOON
		var item := _result_of(id)
		var card := _card(area, _slot(i, columns, wide, size, 10.0), id == recipe, _on_recipe.bind(id))
		var picture := size.y - (80.0 if _big else 66.0)
		UiKit.icon(card, ItemIcons.item(item), Rect2((size.x - picture) * 0.5, 4, picture, picture), soon or not ready)
		UiKit.label(card, Texts.item(item), Rect2(0, picture + 4, size.x, 28), _f(15), Color.WHITE if ready and not soon else UiKit.SOFT,
				HORIZONTAL_ALIGNMENT_CENTER, true)
		UiKit.label(card, "قريبًا" if soon else ("جاهز للصنع" if ready else "مواد ناقصة"), Rect2(0, size.y - 36, size.x, 26), _f(13),
				UiKit.SOFT if soon else (UiKit.GOOD if ready else UiKit.BAD))
	_draw_recipe(frame)


func _side(frame: Control) -> Panel:
	return UiKit.panel(frame, Rect2(16, 74, _side_width, _size.y - 90.0), UiKit.style(Color(1, 1, 1, 0.05), 14))


## Picture, name and what it is for. Returns where the next line starts.
func _draw_head(side: Control, item: String, under := "") -> float:
	var wide := _side_width - 32.0
	var picture := 150.0 if _big else 180.0
	UiKit.icon(side, ItemIcons.item(item), Rect2((_side_width - picture) * 0.5, 8, picture, picture))
	UiKit.label(side, Texts.item(item), Rect2(16, picture + 10, wide, 40), 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	var y := picture + 50.0
	if not under.is_empty():
		UiKit.label(side, under, Rect2(16, y, wide, 28), _f(16), UiKit.SOFT)
		y += 32.0
	var about := UiKit.label(side, Texts.ABOUT.get(item, ""), Rect2(16, y, wide, 52), _f(14), UiKit.SOFT)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.add_theme_constant_override("line_spacing", -8)
	return y + 56.0


func _draw_recipe(frame: Control) -> void:
	var data := Crafting.get_recipe(recipe)
	var side := _side(frame)
	var wide := _side_width - 32.0
	var end := side.size.y
	var y := _draw_head(side, _result_of(recipe))
	var needed := Crafting.ingredients_of(data)
	var line := 46.0 if _big else 42.0
	for id in needed:
		var row := UiKit.panel(side, Rect2(16, y, wide, line), UiKit.style(Color(1, 1, 1, 0.06), 10))
		var want: int = needed[id] * amount
		UiKit.icon(row, ItemIcons.item(id), Rect2(wide - 44, (line - 36) * 0.5, 36, 36))
		UiKit.label(row, Texts.item(id), Rect2(150, 0, wide - 200, line), _f(16), Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
		UiKit.label(row, "%d / %d" % [Inventory.count(id), want], Rect2(12, 0, 130, line), _f(16),
				UiKit.GOOD if Inventory.count(id) >= want else UiKit.BAD, HORIZONTAL_ALIGNMENT_LEFT, true
				).text_direction = Control.TEXT_DIRECTION_LTR
		y += line + 6.0
	if recipe in SOON:
		UiKit.label(side, "سيصبح مفيدًا في تحديث قادم", Rect2(16, end - 74, wide, 58), _f(16), UiKit.SOFT)
		return
	if not job.is_empty():
		var bar := UiKit.button(side, Rect2(16, end - 74, wide, 58), UiKit.style(Color(1, 1, 1, 0.10), 14), _cancel_job)
		_progress = UiKit.panel(bar, Rect2(0, 0, 1, 58), UiKit.style(Color(UiKit.ACCENT, 0.75), 14))
		UiKit.label(bar, "يُصنع: %s — انقر للإلغاء" % Texts.item(_result_of(job["id"])), Rect2(0, 0, wide, 58), 18 if _big else 16,
				Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
		return
	UiKit.label(side, "وقت الصنع: %d ث" % (int(data.get("craftTime", 1)) * amount), Rect2(16, end - 106, wide, 26), _f(14), UiKit.SOFT)
	var able := Crafting.can_craft(data, Inventory, amount)
	var step := 58.0 if _big else 42.0
	var make := UiKit.button(side, Rect2(16, end - 74, wide - step * 2.0 - 58.0, 58), UiKit.style(UiKit.ACCENT if able else Color(1, 1, 1, 0.12), 14),
			start_job, "اصنع", 24, UiKit.INK if able else UiKit.SOFT)
	make.disabled = not able
	var x := 16.0 + wide
	var top := end - 45.0 - step * 0.5
	UiKit.button(side, Rect2(x - step, top, step, step), UiKit.style(Color(1, 1, 1, 0.10), 10), _on_amount.bind(1), "+", _f(20))
	UiKit.label(side, str(amount), Rect2(x - step - 46, top, 46, step), _f(20), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	UiKit.button(side, Rect2(x - step * 2.0 - 46, top, step, step), UiKit.style(Color(1, 1, 1, 0.10), 10), _on_amount.bind(-1), "−", _f(20))


func _draw_bag(frame: Control) -> void:
	var items := Inventory.list_items()
	var columns := 5 if _big else 6
	var wide := _size.x - _side_width - 46.0
	var size := Vector2((wide + 8.0) / columns - 8.0, 138.0 if _big else 96.0)
	var area := _cards_area(frame, "bag", ceili(Inventory.capacity / float(columns)) * (size.y + 8.0))
	for i in Inventory.capacity:
		var r := _slot(i, columns, wide, size, 8.0)
		if i >= items.size():
			UiKit.panel(area, r, UiKit.style(Color(1, 1, 1, 0.03), 12, Color(1, 1, 1, 0.05), 1))
			continue
		var id: String = items[i]["id"]
		_item_card(area, r, id, items[i]["count"], id == _picked and mode == "bag", _on_bag_card.bind(id))


func _item_card(parent: Node, r: Rect2, id: String, count: int, on: bool, action: Callable) -> void:
	var card := _card(parent, r, on, action)
	var picture := r.size.y - (42.0 if _big else 34.0)
	UiKit.icon(card, ItemIcons.item(id), Rect2((r.size.x - picture) * 0.5, 2, picture, picture))
	UiKit.label(card, Texts.item(id), Rect2(0, r.size.y - (36.0 if _big else 30.0), r.size.x, 26), _f(13))
	UiKit.label(card, str(count), Rect2(8, 3, 60, 24), _f(15), Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, true, 5)


func _draw_item(frame: Control) -> void:
	var side := _side(frame)
	var wide := _side_width - 32.0
	if _picked.is_empty() or not Inventory.has(_picked):
		UiKit.label(side, "اختر غرضًا من الحقيبة", Rect2(16, 230, wide, 40), _f(17), UiKit.SOFT)
		return
	_draw_head(side, _picked, "العدد: %d" % Inventory.count(_picked))
	var text := ""
	if world.player.Builder.FREE.has(_picked):
		text = "ضعه في العالم"
	elif _picked == "syringe" or not Items.get_food_def(_picked).is_empty():
		text = "استخدم"
	if not text.is_empty():
		UiKit.button(side, Rect2(_side_width * 0.5 - 110, side.size.y - 74, 220, 58), UiKit.style(UiKit.ACCENT, 14), use_picked, text, 23, UiKit.INK)


func _draw_storage(frame: Control) -> void:
	var side := _side(frame)
	side.mouse_filter = Control.MOUSE_FILTER_PASS
	var items: Array = _box.storage.to_array()
	var wide := _side_width - 20.0
	var rows := ceili(_box.storage.max_slots / 3.0)
	var size := Vector2((wide + 8.0) / 3.0 - 8.0, minf(122.0 if _big else 96.0, (side.size.y - 106.0) / rows - 8.0))
	for i in int(_box.storage.max_slots):
		var r := _slot(i, 3, wide, size, 8.0)
		r.position += Vector2(10, 12)
		if i >= items.size():
			UiKit.panel(side, r, UiKit.style(Color(1, 1, 1, 0.03), 12, Color(1, 1, 1, 0.05), 1))
		else:
			_item_card(side, r, items[i]["id"], items[i]["count"], false, take_out.bind(items[i]["id"]))
	var note := "المس غرضًا لنقله" if _big else "انقر على غرض لنقله"
	if _box.has_method("piece_id"):
		var need: Dictionary = world.upkeep_of(_box)
		note = "تحمي حتى 25 مترًا حولها\nالصيانة كل يوم: %s" % ("مجانية" if need.is_empty() else Texts.cost(need))
	UiKit.label(side, note, Rect2(10, side.size.y - 86, wide, 76), 18 if _big else 15, UiKit.SOFT)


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
		_progress.size.x = (_side_width - 32.0) * (1.0 - job["left"] / job["time"])
	_job_tag.visible = mode.is_empty()
	_job_tag.text = "يُصنع: %s ×%d — %d ث" % [Texts.item(_result_of(job["id"])), job["count"], ceili(job["left"])]
