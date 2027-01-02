extends CanvasLayer
## The bag (E), crafting (C) and storage. The world keeps running behind it.

const TouchControls := preload("res://scripts/ui/touch_controls.gd")
const Crafting := preload("res://scripts/core/crafting.gd")
const Items := preload("res://scripts/core/items.gd")

const TABS := [["all", "الكل"], ["tools", "أدوات"], ["weapons", "أسلحة"], ["build", "بناء"], ["home", "بيت"], ["clothes", "ملابس"], ["care", "نجاة"]]
## recipe id -> tab, in the order they are shown.
const RECIPES := {
	"stone_axe": "tools", "stone_pickaxe": "tools", "hammer": "tools", "torch": "tools", "building_plan": "tools",
	"campfire": "care", "bandage": "care", "bed": "home", "wooden_box": "home", "wooden_door": "build",
	"furnace": "home", "workbench": "home", "metal_hatchet": "tools", "metal_pickaxe": "tools", "syringe": "care",
	"spear": "weapons", "bow": "weapons", "arrow": "weapons", "machete": "weapons", "pistol": "weapons", "ammo": "weapons",
	"cloth_cap": "clothes", "cloth_shirt": "clothes", "cloth_pants": "clothes", "bandana": "clothes",
	"wolf_hood": "clothes", "hide_vest": "clothes", "hide_pants": "clothes", "leather_gloves": "clothes", "leather_boots": "clothes",
	"metal_mask": "clothes", "metal_plate": "clothes", "hazmat": "clothes",
	"shelf": "home", "lantern": "home", "rug": "home", "research_table": "home", "workbench2": "home",
	"high_fence": "build", "fence_gate": "build", "garage_door": "build",
}
const SIZE := Vector2(1100, 610)

var mode := ""  # "", "bag", "craft" or "storage"
var recipe := "stone_axe"
var amount := 1
## The running craft: {id, left, time, count}; {} = idle.
var job: Dictionary = {}

var _tab := "all"
var _picked := -1  # a slot of the bag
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
	GameEvents.crafting_opened.connect(open.bind("craft"))
	GameEvents.storage_changed.connect(func(node: Node3D) -> void: _dirty = _dirty or node == _box)


func _process(delta: float) -> void:
	_run_job(delta)
	if mode == "storage" and (not is_instance_valid(_box) or _box.is_queued_for_deletion()
			or _box.global_position.distance_to(world.player.global_position) > 7.0):
		close()
	if get_viewport().gui_is_dragging():
		return  # the slot under the finger must stay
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
	_picked = -1
	_shade.visible = true
	world.player.input_locked = true
	if world.player.builder.active:
		world.player.builder.stop()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_draw()


func close() -> void:
	Sfx.play("click")
	mode = ""
	_box = null
	_shade.visible = false
	UiKit.clear(_root)
	_scroll = null
	_progress = null
	world.player.input_locked = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	world.player.sync_hand(true)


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


## The part right of the side panel. It scrolls when there is more.
func _cards_area(frame: Control, page: String, tall: float) -> Control:
	var from := _side_width + 32.0
	var r := Rect2(from, 74, _size.x - from - 14.0, _size.y - 88.0)
	var inside := Control.new()
	inside.mouse_filter = Control.MOUSE_FILTER_PASS
	inside.custom_minimum_size = Vector2(r.size.x, tall)
	if not _big and tall <= r.size.y:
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
	var tab := Vector2(minf(108.0 if _big else 82.0, (_size.x - 434.0) / TABS.size() - 8.0), 46 if _big else 34)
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
		var lacks := _lacks(id)
		var ready := lacks.is_empty() and Crafting.can_craft(Crafting.get_recipe(id), Inventory)
		var item := _result_of(id)
		var card := _card(area, _slot(i, columns, wide, size, 10.0), id == recipe, _on_recipe.bind(id))
		var picture := size.y - (80.0 if _big else 66.0)
		UiKit.icon(card, ItemIcons.item(item), Rect2((size.x - picture) * 0.5, 4, picture, picture), not ready)
		UiKit.label(card, Texts.item(item), Rect2(0, picture + 4, size.x, 28), _f(15), Color.WHITE if ready else UiKit.SOFT,
				HORIZONTAL_ALIGNMENT_CENTER, true)
		UiKit.label(card, lacks if not lacks.is_empty() else ("جاهز للصنع" if ready else "مواد ناقصة"), Rect2(0, size.y - 36, size.x, 26), _f(13),
				UiKit.SOFT if not lacks.is_empty() else (UiKit.GOOD if ready else UiKit.BAD))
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
	var about := UiKit.label(side, Texts.about(item), Rect2(16, y, wide, 52), _f(14), UiKit.SOFT)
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
	var lacks := _lacks(recipe)
	if not lacks.is_empty() and job.is_empty():
		var price := Crafting.learn_cost(recipe)
		if not Inventory.knows(recipe) and world.player.is_near("research"):
			var can: bool = Inventory.has("scrap", price)
			UiKit.button(side, Rect2(16, end - 74, wide, 58), UiKit.style(UiKit.ACCENT if can else Color(1, 1, 1, 0.12), 14), _on_learn,
					"تعلّم — %d خردة" % price, 21, UiKit.INK if can else UiKit.SOFT).disabled = not can
		else:
			UiKit.label(side, lacks if Inventory.knows(recipe) else "تعلّمها عند طاولة البحث (%d خردة)" % price, Rect2(16, end - 74, wide, 58), _f(16), UiKit.ACCENT)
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


## The slots behind the belt, and the belt itself below them.
func _draw_bag(frame: Control) -> void:
	var bag := Inventory.bag()
	var columns := 6
	var from := Vector2(_side_width + 32.0, 74.0)
	var rows := ceili((bag.max_slots - bag.belt) / float(columns))
	var size := Vector2((_size.x - _side_width - 46.0 + 8.0) / columns - 8.0, minf((_size.y - 88.0 - 38.0 + 8.0) / (rows + 1) - 8.0, 106.0))
	var step := size + Vector2(8, 8)
	for i in range(bag.belt, bag.max_slots):
		var k := i - bag.belt
		SlotView.make(frame, Rect2(from + Vector2(k % columns, k / columns) * step, size), bag, i, i == _picked, self)
	var y := from.y + rows * step.y
	UiKit.label(frame, "الشريط السفلي", Rect2(from.x, y, _size.x - _side_width - 46.0, 34), _f(16), UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER, true)
	for i in bag.belt:
		SlotView.make(frame, Rect2(from + Vector2(i * step.x, y - from.y + 38.0), size), bag, i, i == _picked, self)
	UiKit.button(frame, Rect2(from.x, 16, 110, 44), UiKit.style(Color(1, 1, 1, 0.10), 12), Inventory.sort_bag, "فرز", _f(17))


func _draw_item(frame: Control) -> void:
	var side := _side(frame)
	var wide := _side_width - 32.0
	var item := Inventory.bag().at(_picked)
	if item.is_empty():
		_draw_wear(side)
		return
	var id: String = item["id"]
	var tool := ToolRules.HITS.has(id)
	_draw_head(side, id, "المتانة: %d%%" % roundi(ToolRules.condition(item) * 100) if tool else "العدد: %d" % item["count"])
	var end := side.size.y
	var half := (wide - 10.0) * 0.5
	var plain := UiKit.style(Color(1, 1, 1, 0.12), 12)
	UiKit.button(side, Rect2(16, end - 138, half, 52), plain, slot_quick.bind(Inventory.bag(), _picked),
			"إلى الحقيبة" if _picked < Inventory.BELT else "إلى الشريط", _f(17))
	if tool:
		UiKit.button(side, Rect2(26 + half, end - 138, half, 52), plain, _on_repair, "أصلحه", _f(17)).disabled = ToolRules.condition(item) >= 1.0
	else:
		UiKit.button(side, Rect2(26 + half, end - 138, half, 52), plain, _on_split, "قسّم النصف", _f(17)).disabled = item["count"] < 2
	UiKit.button(side, Rect2(16, end - 202, wide, 52), plain, drop_picked, "ارمِه", _f(17))
	var text := ""
	if world.player.is_usable(id):
		text = "استخدم"
	elif ClothingRules.slot_of(id) >= 0:
		text = "البسه"
	elif world.player.Builder.FREE.has(id) or SlotInventory.is_handy(id):
		text = "أمسكه بيدك"
	if not text.is_empty():
		UiKit.button(side, Rect2(16, end - 74, wide, 58), UiKit.style(UiKit.ACCENT, 14), use_picked, text, 23, UiKit.INK)


## Nothing chosen: the survivor and what he wears.
func _draw_wear(side: Control) -> void:
	var wear := Inventory.wear
	var wide := side.size.x
	var box := 72.0 if _big else 62.0
	var tall := side.size.y - 128.0
	Portrait.make(side, Rect2(box + 14, 6, wide - box * 2.0 - 28, tall), world.player.look, wear.ids(), world.player.hand())
	var names := ["الرأس", "الوجه", "الصدر", "الدرع", "الساق", "اليدان", "القدم"]
	for i in 7:
		var right := i < 4
		var step := tall / 4.0
		var at := Vector2(wide - box - 8 if right else 8.0, 8.0 + (i if right else i - 4) * step)
		SlotView.make(side, Rect2(at, Vector2(box, minf(box, step - 26.0))), wear, i, false, self)
		UiKit.label(side, names[i], Rect2(at.x - 8, at.y + minf(box, step - 26.0) - 1, box + 16, 24), _f(13), UiKit.SOFT)
	var safe := Inventory.protection()
	var lines := [["hit", "الضرب"], ["cold", "البرد"], ["rad", "الإشعاع"]]
	for i in 3:
		var w := (wide - 32.0) / 3.0
		UiKit.panel(side, Rect2(10 + i * (w + 6), side.size.y - 116, w, 54), UiKit.style(Color(1, 1, 1, 0.06), 10))
		UiKit.label(side, lines[i][1], Rect2(10 + i * (w + 6), side.size.y - 116, w, 26), _f(13), UiKit.SOFT)
		UiKit.label(side, "%d%%" % roundi(safe[lines[i][0]] * 100), Rect2(10 + i * (w + 6), side.size.y - 92, w, 28), _f(17), UiKit.GOOD, HORIZONTAL_ALIGNMENT_CENTER, true)
	var help := "المس غرضًا لتراه، واسحبه لتنقله" if _big else "انقر لترى الغرض، واسحبه لتنقله\nShift: النصف — الزر الأيمن: نقل سريع"
	UiKit.label(side, help, Rect2(6, side.size.y - 58, wide - 12, 52), 16 if _big else 13, UiKit.SOFT)


func _draw_storage(frame: Control) -> void:
	var side := _side(frame)
	side.mouse_filter = Control.MOUSE_FILTER_PASS
	var wide := _side_width - 20.0
	var store: SlotInventory = _box.storage
	var columns := 3 if store.max_slots <= 12 else 6
	var rows := ceili(store.max_slots / float(columns))
	var size := Vector2((wide + 8.0) / columns - 8.0, minf(122.0 if _big else 96.0, (side.size.y - 106.0) / rows - 8.0))
	for i in store.max_slots:
		SlotView.make(side, Rect2(Vector2(10, 12) + Vector2(i % columns, i / columns) * (size + Vector2(8, 8)), size), store, i, false, self)
	var note := "المس غرضًا لنقله، أو اسحبه" if _big else "انقر على غرض لنقله، أو اسحبه"
	if _box.has_method("piece_id"):
		var need: Dictionary = world.upkeep_of(_box)
		note = "تحمي حتى 25 مترًا حولها\nالصيانة كل يوم: %s" % ("مجانية" if need.is_empty() else Texts.cost(need))
	if _box.has_method("toggle"):
		var lit: bool = _box.is_lit()
		var y := 12.0 + rows * (size.y + 8.0) + 10.0
		UiKit.button(side, Rect2(10, y, wide, 54), UiKit.style(Color(0.55, 0.20, 0.14) if lit else UiKit.ACCENT, 14), _on_toggle,
				"إيقاف" if lit else "تشغيل", 22, Color.WHITE if lit else UiKit.INK)
		note = {"campfire": "خشب للنار، ولحم نيء ليُطبخ", "furnace": "خشب + خام الحديد = قطع معدن", "recycler": "ضع أغراضًا لا تحتاجها لتصبح مواد"}[_box.kind]
	UiKit.label(side, note, Rect2(10, side.size.y - 86, wide, 76), 18 if _big else 15, UiKit.SOFT)


# --- clicks ---

func _on_tab(id: String) -> void:
	_tab = id
	_draw()


func _on_recipe(id: String) -> void:
	recipe = id
	amount = 1
	_draw()


## What a recipe needs besides its materials ("" = nothing).
func _lacks(id: String) -> String:
	if not Inventory.knows(id):
		return "غير معروفة"
	return "تحتاج طاولة عمل %d" % Crafting.bench_of(id) if world.player.bench_level() < Crafting.bench_of(id) else ""


func _on_learn() -> void:
	if Inventory.learn(recipe):
		GameEvents.show_message("تعلّمت: %s" % Texts.item(_result_of(recipe)))
	_dirty = true


func _on_repair() -> void:
	if not world.player.is_near("workbench"):
		GameEvents.show_message("الإصلاح عند طاولة العمل")
	elif Inventory.repair(_picked):
		GameEvents.show_message("تم الإصلاح")
	else:
		GameEvents.show_message("تحتاج %s" % Texts.cost(Inventory.repair_cost(_picked)))
	_dirty = true


func _on_toggle() -> void:
	if not _box.toggle():
		GameEvents.show_message("ضع خشبًا أولًا" if _box.kind != "recycler" else "ضع شيئًا لتفكيكه")
	_dirty = true


func _on_amount(step: int) -> void:
	amount = clampi(amount + step, 1, 20)
	_draw()


## From a SlotView. Beside an open box a click carries the stack over.
func slot_clicked(inv: SlotInventory, slot: int) -> void:
	if mode == "storage" or inv == Inventory.wear:
		slot_quick(inv, slot)
	else:
		_picked = slot if slot != _picked and not inv.at(slot).is_empty() else -1
		_draw()


## To the other side: box and bag, or belt and bag.
func slot_quick(inv: SlotInventory, slot: int) -> void:
	if inv.at(slot).is_empty():
		return
	var bag := Inventory.bag()
	if mode != "storage" and inv == bag and Inventory.put_on(slot):
		_picked = -1
		_dirty = true
		return
	var to := bag if mode != "storage" or inv != bag else _box.storage as SlotInventory
	if Inventory.send_slot(inv, slot, to) == 0:
		GameEvents.show_message("لا يوجد مكان هناك")
	_picked = -1
	_dirty = true


func slot_dropped(from_inv: SlotInventory, from: int, to_inv: SlotInventory, to: int, half: bool) -> void:
	var amount := maxi(1, int(from_inv.at(from).get("count", 0)) / 2) if half else 0
	Inventory.move_slot(from_inv, from, to_inv, to, amount)
	_picked = -1
	_dirty = true


func _on_split() -> void:
	if Inventory.split_slot(_picked) == 0:
		GameEvents.show_message("لا توجد خانة فارغة")
	_dirty = true


## Puts the whole stack on the ground in front of the player.
func drop_picked() -> void:
	var item := Inventory.bag().at(_picked).duplicate()
	if item.is_empty():
		return
	Inventory.bag().take(_picked, item["count"])
	Inventory.changed.emit()
	var player: CharacterBody3D = world.player
	var from := player.global_position + Vector3(0, 0.6, 0)
	var ahead := from - player.global_basis.z * 1.2
	# Not through a wall.
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, ahead, 5))
	var at: Vector3 = ahead if hit.is_empty() else from
	at.y = maxf(player.global_position.y, 0.0)
	var pickup: Node3D = world.drop_item(item["id"], item["count"], int(item.get("wear", 0)), at)
	pickup.waits = true
	Sfx.play("place")
	_picked = -1
	_dirty = true


func use_picked() -> void:
	var id: String = Inventory.bag().at(_picked).get("id", "")
	if Inventory.put_on(_picked):
		_picked = -1
		_dirty = true
	elif world.player.is_usable(id):
		if not world.player._is_full(id):
			world.player.use_item(id)
		_dirty = true
	else:
		var slot := _picked
		close()
		world.player.equip(slot)


# --- crafting takes time ---

static func _result_of(id: String) -> String:
	return Crafting.get_recipe(id)["result"]["itemId"]


func start_job() -> bool:
	var data := Crafting.get_recipe(recipe)
	if not job.is_empty() or not _lacks(recipe).is_empty() or not Crafting.can_craft(data, Inventory, amount):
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
		Sfx.play("craft")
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
