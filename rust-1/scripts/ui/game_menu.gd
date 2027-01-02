extends CanvasLayer
## The bag (E), crafting (C) and storage. The world keeps running behind it.

const TouchControls := preload("res://scripts/ui/touch_controls.gd")
const Crafting := preload("res://scripts/core/crafting.gd")
const Items := preload("res://scripts/core/items.gd")

const TABS := [["all", "الكل"], ["tools", "أدوات"], ["weapons", "أسلحة"], ["build", "بناء"], ["home", "معيشة"], ["care", "طب وثياب"]]
## recipe id -> tab, in the order they are shown.
const RECIPES := {
	"rock": "tools", "stone_axe": "tools", "stone_pickaxe": "tools", "hammer": "tools", "torch": "tools", "building_plan": "tools",
	"spear": "weapons", "campfire": "home", "bed": "home", "wooden_box": "build", "wooden_door": "build",
	"workbench": "build", "bow": "weapons", "arrow": "weapons", "club": "weapons", "bandage": "care", "cloth_suit": "care",
	"leather_suit": "care", "palisade": "build", "spikes": "build", "bridge": "build", "farm": "home", "seeds": "home",
	"rain_collector": "home", "drying_rack": "home", "map": "tools", "furnace": "build", "anvil": "build",
	"iron_axe": "tools", "iron_pickaxe": "tools", "compass": "tools", "shield": "weapons", "crossbow": "weapons",
	"bolt": "weapons", "machete": "weapons", "gate": "build", "watchtower": "build", "cooking_pot": "home",
	"winter_coat": "care", "syringe": "care", "sword": "weapons", "metal_armor": "care",
	"pistol": "weapons", "ammo": "weapons",
}
const BENCHES := {"Workbench": "طاولة العمل", "Anvil": "السندان"}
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
var _seen := 0  # the contents of the open box, to notice a change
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
	Inventory.worn_changed.connect(func() -> void: _dirty = true)
	GameEvents.storage_opened.connect(_on_storage_opened)


func _process(delta: float) -> void:
	_run_job(delta)
	_watch_fixture()
	if mode == "storage" and (not is_instance_valid(_box) or _box.is_queued_for_deletion()
			or _box.global_position.distance_to(world.player.global_position) > 7.0):
		close()
	if get_viewport().gui_is_dragging():
		return  # the slot under the finger must stay
	if _dirty and not mode.is_empty():
		_draw()
	_dirty = false


## The open fire or furnace goes on working: show it.
func _watch_fixture() -> void:
	if mode != "storage" or not is_instance_valid(_box) or not _box is Fixture or _box.processor == null:
		return
	if _progress:
		_progress.size.x = maxf(1.0, (_side_width - 20.0) * _box.processor.progress())
	var now: int = _box.storage.items.hash()
	if now != _seen:
		_seen = now
		_dirty = true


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


## The part right of the side panel. It scrolls when there are too many cards.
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
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER if _big else ScrollContainer.SCROLL_MODE_AUTO
	_scroll.set_meta("page", page)
	_scroll.add_child(inside)
	frame.add_child(_scroll)
	_scroll.set_deferred("scroll_vertical", _scrolled.get(page, 0))
	return inside


## Card number i, from right to left.
static func _slot(i: int, columns: int, wide: float, card: Vector2, gap: float) -> Rect2:
	return Rect2(wide - (card.x + gap) * (i % columns + 1) + gap, (card.y + gap) * (i / columns), card.x, card.y)


func _draw_crafting(frame: Control) -> void:
	var tab := Vector2(98, 46) if _big else Vector2(88, 34)
	for i in TABS.size():
		var on: bool = TABS[i][0] == _tab
		UiKit.button(frame, Rect2(Vector2(_size.x - 342 - tab.x - i * (tab.x + 6), 37 - tab.y * 0.5), tab),
				UiKit.style(UiKit.ACCENT if on else Color(1, 1, 1, 0.08), int(tab.y * 0.5)),
				_on_tab.bind(TABS[i][0]), TABS[i][1], _f(14), UiKit.INK if on else UiKit.SOFT)
	var ids := RECIPES.keys().filter(func(id: String) -> bool: return _tab == "all" or RECIPES[id] == _tab)
	var bench := {"": true, "Workbench": world.has_bench("Workbench"), "Anvil": world.has_bench("Anvil")}
	var columns := 4 if _big else 5
	var wide := _size.x - _side_width - 46.0
	var size := Vector2((wide + 10.0) / columns - 10.0, 204.0 if _big else 166.0)
	var area := _cards_area(frame, "craft " + _tab, ceili(ids.size() / float(columns)) * (size.y + 10.0))
	for i in ids.size():
		var id: String = ids[i]
		var data := Crafting.get_recipe(id)
		var here: bool = bench[Crafting.station_of(data)]
		var ready := here and Crafting.can_craft(data, Inventory)
		var item := _result_of(id)
		var card := _card(area, _slot(i, columns, wide, size, 10.0), id == recipe, _on_recipe.bind(id))
		var picture := size.y - (80.0 if _big else 66.0)
		UiKit.icon(card, ItemIcons.item(item), Rect2((size.x - picture) * 0.5, 4, picture, picture), not ready)
		UiKit.label(card, Texts.item(item), Rect2(0, picture + 4, size.x, 28), _f(15), Color.WHITE if ready else UiKit.SOFT,
				HORIZONTAL_ALIGNMENT_CENTER, true)
		var state: String = "جاهز للصنع" if ready else ("مواد ناقصة" if here else BENCHES[data["station"]])
		UiKit.label(card, state, Rect2(0, size.y - 36, size.x, 26), _f(13), UiKit.GOOD if ready else (UiKit.BAD if here else UiKit.SOFT))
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
	var bench := Crafting.station_of(data)
	if not bench.is_empty() and not world.has_bench(bench):
		UiKit.label(side, tr("يُصنع قرب %s") % tr(BENCHES[bench]), Rect2(16, end - 74, wide, 58), _f(18), UiKit.ACCENT,
				HORIZONTAL_ALIGNMENT_CENTER, true)
		return
	if not job.is_empty():
		var bar := UiKit.button(side, Rect2(16, end - 74, wide, 58), UiKit.style(Color(1, 1, 1, 0.10), 14), _cancel_job)
		_progress = UiKit.panel(bar, Rect2(0, 0, 1, 58), UiKit.style(Color(UiKit.ACCENT, 0.75), 14))
		UiKit.label(bar, tr("يُصنع: %s — انقر للإلغاء") % Texts.item(_result_of(job["id"])), Rect2(0, 0, wide, 58), 18 if _big else 16,
				Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
		return
	UiKit.label(side, tr("وقت الصنع: %d ث") % (int(data.get("craftTime", 1)) * amount), Rect2(16, end - 106, wide, 26), _f(14), UiKit.SOFT)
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
		_draw_worn(side)
		var help := "المس غرضًا لتراه\nواسحبه لتنقله" if _big else "انقر على غرض لتراه\nواسحبه لتنقله\nShift مع السحب: النصف فقط\nالزر الأيمن: نقل سريع"
		UiKit.label(side, help, Rect2(16, 250, wide, 200), _f(17), UiKit.SOFT)
		return
	var id: String = item["id"]
	var under := tr("العدد: %d") % item["count"]
	if Inventory.is_spoiled(_picked):
		under = "فاسد! أكله يؤذيك"
	elif Weapons.LASTS.has(id):
		under = tr("الحالة: %d من 100") % ceili(Weapons.condition(item) * 100.0)
	_draw_head(side, id, under)
	var end := side.size.y
	var third := (wide - 16.0) / 3.0
	var plain := UiKit.style(Color(1, 1, 1, 0.12), 12)
	UiKit.button(side, Rect2(16, end - 138, third, 52), plain, slot_quick.bind(Inventory.bag(), _picked),
			"إلى الحقيبة" if _picked < Inventory.BELT else "إلى الشريط", _f(15))
	UiKit.button(side, Rect2(24 + third, end - 138, third, 52), plain, _on_split, "قسّم النصف", _f(15)).disabled = item["count"] < 2
	UiKit.button(side, Rect2(32 + third * 2.0, end - 138, third, 52), plain, drop_picked, "ارمِه", _f(15))
	var cost := Inventory.repair_cost(_picked)
	if not cost.is_empty():
		var able := cost.keys().all(func(need: String) -> bool: return Inventory.has(need, cost[need]))
		var fix := UiKit.button(side, Rect2(16, end - 196, wide, 50), plain, Inventory.repair.bind(_picked),
				tr("إصلاح: %s") % Texts.cost(cost), _f(15), UiKit.GOOD if able else UiKit.BAD)
		fix.disabled = not able
	var text := ""
	if world.player.is_usable(id):
		text = "استخدم"
	elif not Clothing.part_of(id).is_empty():
		text = "البسه"
	elif Fixtures.ALL.has(id) or SlotInventory.is_handy(id):
		text = "أمسكه بيدك"
	if not text.is_empty():
		UiKit.button(side, Rect2(16, end - 74, wide, 58), UiKit.style(UiKit.ACCENT, 14), use_picked, text, 23, UiKit.INK)


## What the player wears, above the help text. A click takes it off.
func _draw_worn(side: Control) -> void:
	var wide := _side_width - 32.0
	UiKit.label(side, "ما ترتديه", Rect2(16, 10, wide, 34), _f(17), UiKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER, true)
	var half := (wide - 10.0) * 0.5
	for i in 2:
		var part: String = ["body", "shield"][i]
		var id: String = Inventory.worn[part]
		var card := _card(side, Rect2(16 + (1 - i) * (half + 10.0), 50, half, 170), false, Inventory.take_off.bind(part))
		UiKit.label(card, ["الثياب", "الدرع"][i] if id.is_empty() else Texts.item(id), Rect2(0, 130, half, 34), _f(15),
				UiKit.SOFT if id.is_empty() else Color.WHITE)
		if not id.is_empty():
			UiKit.icon(card, ItemIcons.item(id), Rect2((half - 120.0) * 0.5, 8, 120, 120))


func _draw_storage(frame: Control) -> void:
	var side := _side(frame)
	side.mouse_filter = Control.MOUSE_FILTER_PASS
	var wide := _side_width - 20.0
	var store: SlotInventory = _box.storage
	var rows := ceili(store.max_slots / 3.0)
	var size := Vector2((wide + 8.0) / 3.0 - 8.0, minf(122.0 if _big else 96.0, (side.size.y - 130.0) / rows - 8.0))
	for i in store.max_slots:
		SlotView.make(side, Rect2(Vector2(10, 12) + Vector2(i % 3, i / 3) * (size + Vector2(8, 8)), size), store, i, false, self)
	var note := "المس غرضًا لنقله، أو اسحبه" if _big else "انقر على غرض لنقله، أو اسحبه"
	if _box.has_method("piece_id"):
		var need: Dictionary = world.upkeep_of(_box)
		note = tr("تحمي حتى 25 مترًا حولها\nالصيانة كل يوم: %s") % ("مجانية" if need.is_empty() else Texts.cost(need))
	elif _box is Fixture and _box.def.has("note"):
		note = _box.def["note"]
		_draw_progress(side, wide)
	UiKit.label(side, note, Rect2(10, side.size.y - 86, wide, 76), 18 if _big else 15, UiKit.SOFT)


## How far the meat, the ore or the harvest is.
func _draw_progress(side: Control, wide: float) -> void:
	UiKit.panel(side, Rect2(10, side.size.y - 118, wide, 18), UiKit.style(Color(1, 1, 1, 0.10), 9))
	_progress = UiKit.panel(side, Rect2(10, side.size.y - 118, 1, 18), UiKit.style(UiKit.ACCENT, 9))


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


## From a SlotView. Beside an open box a click carries the stack over.
func slot_clicked(inv: SlotInventory, slot: int) -> void:
	if mode == "storage":
		slot_quick(inv, slot)
	else:
		_picked = slot if slot != _picked and not inv.at(slot).is_empty() else -1
		_draw()


## To the other side: box and bag, or belt and bag.
func slot_quick(inv: SlotInventory, slot: int) -> void:
	if inv.at(slot).is_empty():
		return
	var bag := Inventory.bag()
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


## The whole stack goes to the ground in front of the player.
func drop_picked() -> void:
	var stack := Inventory.take_stack(_picked)
	if stack.is_empty():
		return
	world.drop_item(stack, world.spot_ahead()).waits = true
	_picked = -1
	_dirty = true


func use_picked() -> void:
	var id: String = Inventory.bag().at(_picked).get("id", "")
	if world.player.is_usable(id):
		if not world.player._is_full(id):
			world.player.use_item(id, _picked)
		_dirty = true
	elif not Clothing.part_of(id).is_empty():
		Inventory.wear(_picked)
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
	var bench := Crafting.station_of(data)
	if not job.is_empty() or not Crafting.can_craft(data, Inventory, amount) or (not bench.is_empty() and not world.has_bench(bench)):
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
		Sound.play("craft")
		GameEvents.show_message(tr("تم صنع: %s") % Texts.item(_result_of(job["id"])))
		job["count"] -= 1
		job["left"] = job["time"]
		if job["count"] <= 0:
			job = {}
			_dirty = true
			return
	if _progress and mode == "craft":
		_progress.size.x = (_side_width - 32.0) * (1.0 - job["left"] / job["time"])
	_job_tag.visible = mode.is_empty()
	_job_tag.text = tr("يُصنع: %s ×%d — %d ث") % [Texts.item(_result_of(job["id"])), job["count"], ceili(job["left"])]
