extends CanvasLayer
## The game screen: vital bars, materials, messages, belt, upgrade panel.
## Driven by GameEvents only.

const TouchControls := preload("res://scripts/ui/touch_controls.gd")
const Builder := preload("res://scripts/player/builder.gd")

const COUNTED := ["wood", "stone", "iron", "cloth", "frag"]

var health_bar: ProgressBar
var hunger_bar: ProgressBar
var thirst_bar: ProgressBar
var stamina_bar: ProgressBar
var temperature_bar: ProgressBar
var message_label: Label
var belt: Control
var upgrade_panel: Control

var _day: Label
var _keys: Label
var _vitals: Control
var _prompt: Label
var _chips: Control
var _build_keys: Label
var _hint: Panel
var _hint_text: Label
var _slots: Control
var _in_hand: Label
var _chosen := 0
var _building := false
var _piece := ""
var _tag: Control
var _target: Node3D
var _has_hammer := false
var _drawn := ""
var _message_time := 0.0
var _goal: Panel
var _goal_text: Label
var _goal_count: Label
var _foe: Control
var _foe_time := 0.0
var _hit_mark: Label
var _blood: ColorRect
var _radiation: Label


func _ready() -> void:
	_build_bars()
	_build_texts()
	_build_belt()
	upgrade_panel = UiKit.anchor(self, 0.0, 0.5)
	_tag = UiKit.anchor(self, 0.5, 0.5)
	GameEvents.message_shown.connect(_on_message)
	GameEvents.player_health_changed.connect(func(now: float, _most: float) -> void: health_bar.value = now)
	GameEvents.player_hunger_changed.connect(func(now: float, _most: float) -> void: hunger_bar.value = now)
	GameEvents.player_vitals_changed.connect(_on_vitals)
	GameEvents.day_changed.connect(func(day: int) -> void: _day.text = tr("اليوم %d") % day)
	GameEvents.build_mode_changed.connect(_on_build_mode)
	GameEvents.build_tier_changed.connect(_on_piece_selected)
	GameEvents.build_hint_changed.connect(_on_build_hint)
	GameEvents.target_changed.connect(_on_target)
	GameEvents.goal_changed.connect(_on_goal)
	GameEvents.creature_hit.connect(_on_hit)
	GameEvents.player_hurt.connect(func(amount: float) -> void: _blood.color.a = clampf(0.15 + amount * 0.012, 0.0, 0.5))
	Inventory.changed.connect(_refresh_counts)
	Inventory.changed.connect(_draw_belt)
	GameEvents.belt_changed.connect(func(slot: int) -> void:
		_chosen = slot
		_draw_belt())
	Controls.changed.connect(_fit_controls)
	Settings.changed.connect(_on_language)
	get_viewport().size_changed.connect(_fit_controls)
	_refresh_counts()
	_fit_controls()


func _process(delta: float) -> void:
	if _message_time > 0.0:
		_message_time -= delta
		message_label.modulate.a = clampf(_message_time * 2.0, 0.0, 1.0)
	_foe_time = maxf(0.0, _foe_time - delta)
	_foe.visible = _foe_time > 0.0
	_hit_mark.modulate.a = move_toward(_hit_mark.modulate.a, 0.0, delta * 4.0)
	_blood.color.a = move_toward(_blood.color.a, 0.0, delta * 0.9)
	var poison: float = get_parent().player.radiation
	_radiation.text = tr("إشعاع: %d من 100") % ceili(poison) if poison >= 1.0 else ""
	_draw_target()


# --- building the screen ---

func _build_bars() -> void:
	_vitals = UiKit.anchor(self, 0.0, 1.0)
	var corner := _vitals
	UiKit.panel(corner, Rect2(14, -150, 240, 136), UiKit.style(Color(UiKit.INK, 0.66), 10))
	health_bar = _bar(corner, 0, Color(0.82, 0.22, 0.22), "الصحة")
	hunger_bar = _bar(corner, 1, Color(0.82, 0.52, 0.12), "الجوع")
	thirst_bar = _bar(corner, 2, Color(0.16, 0.52, 0.86), "العطش")
	stamina_bar = _bar(corner, 3, Color(0.22, 0.62, 0.32), "اللياقة")
	temperature_bar = _bar(corner, 4, Color(0.78, 0.38, 0.22), "الدفء")
	_radiation = UiKit.label(corner, "", Rect2(264, -141, 200, 26), 17, Color(0.62, 1.0, 0.35), HORIZONTAL_ALIGNMENT_LEFT, true, 7)


func _bar(parent: Node, row: int, color: Color, caption: String) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 20)
	bar.position = Vector2(24, -141 + row * 24)
	bar.size = Vector2(220, 20)
	bar.value = 100.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN  # empties towards the right, like Arabic reads
	bar.add_theme_stylebox_override("background", UiKit.style(Color(0, 0, 0, 0.55), 5))
	bar.add_theme_stylebox_override("fill", UiKit.style(color, 5))
	parent.add_child(bar)
	UiKit.label(bar, caption, Rect2(0, -3, 212, 20), 13, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
	return bar


func _build_texts() -> void:
	_blood = ColorRect.new()
	_blood.color = Color(0.75, 0.05, 0.05, 0.0)
	_blood.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blood)
	move_child(_blood, 0)
	var middle := UiKit.anchor(self, 0.5, 0.5)
	_hit_mark = UiKit.label(middle, "×", Rect2(-20, -22, 40, 40), 30, UiKit.BAD, HORIZONTAL_ALIGNMENT_CENTER, true, 6)
	_hit_mark.modulate.a = 0.0
	UiKit.panel(middle, Rect2(-2, -2, 4, 4), UiKit.style(Color(1, 1, 1, 0.9), 2, Color(0, 0, 0, 0.5), 1))
	_prompt = UiKit.label(middle, "", Rect2(-200, 26, 400, 30), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true, 7)
	message_label = UiKit.label(middle, "", Rect2(-420, 112, 840, 36), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true, 8)
	message_label.modulate.a = 0.0

	var left := UiKit.anchor(self, 0.0, 0.0)
	UiKit.panel(left, Rect2(16, 12, 96, 30), UiKit.style(Color(UiKit.INK, 0.72), 15))
	_day = UiKit.label(left, "اليوم 1", Rect2(16, 12, 96, 30), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	_chips = UiKit.anchor(self, 1.0, 0.0)

	var corner := UiKit.anchor(self, 1.0, 1.0)
	_keys = UiKit.label(corner, "",
			Rect2(-460, -64, 446, 52), 14, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, false, 6)

	var top := UiKit.anchor(self, 0.5, 0.0)
	_hint = UiKit.panel(top, Rect2(-190, 58, 380, 40), UiKit.style(Color(UiKit.INK, 0.80), 20))
	_hint_text = UiKit.label(_hint, "", Rect2(0, 0, 380, 40), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	_hint.visible = false
	_foe = UiKit.anchor(self, 0.5, 0.0)

	_goal = UiKit.panel(UiKit.anchor(self, 1.0, 0.0), Rect2(-356, 52, 340, 62), UiKit.style(Color(UiKit.INK, 0.66), 12))
	UiKit.label(_goal, "هدفك الآن", Rect2(170, 4, 156, 24), 14, UiKit.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, true)
	_goal_count = UiKit.label(_goal, "", Rect2(14, 4, 120, 24), 14, UiKit.GOOD, HORIZONTAL_ALIGNMENT_LEFT, true)
	_goal_count.text_direction = Control.TEXT_DIRECTION_LTR
	_goal_text = UiKit.label(_goal, "", Rect2(10, 28, 318, 28), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	_goal_text.clip_text = true


## The belt at the bottom, with the name of what is in the hand above it.
func _build_belt() -> void:
	belt = UiKit.anchor(self, 0.5, 1.0)
	_slots = UiKit.anchor(belt, 0.0, 0.0)
	_in_hand = UiKit.label(belt, "", Rect2(-240, -136, 480, 30), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true, 7)
	_build_keys = UiKit.label(belt, "", Rect2(-320, -166, 640, 28), 15, Color.WHITE,
			HORIZONTAL_ALIGNMENT_CENTER, false, 6)


func _draw_belt() -> void:
	UiKit.clear(_slots)
	var side := 76.0 if Controls.touch else 82.0
	for i in Inventory.BELT:
		SlotView.make(_slots, Rect2((i - Inventory.BELT * 0.5) * (side + 8.0) + 4.0, -side - 14.0, side, side), Inventory.bag(), i, i == _chosen)
	_draw_name()


func _draw_name() -> void:
	if _building and not _piece.is_empty():
		_in_hand.text = "%s — %s" % [Builder.name_of(_piece), Texts.cost(Builder.cost_of(_piece))]
	else:
		var id: String = Inventory.bag().at(_chosen).get("id", "")
		_in_hand.text = Texts.item(id) if not id.is_empty() else ""
	_build_keys.visible = _building and not Controls.touch


## The belt slot under a finger, or -1.
func belt_at(point: Vector2) -> int:
	for view: SlotView in _slots.get_children():
		if view.get_global_rect().grow(4.0).has_point(point):
			return view.slot
	return -1


# --- events ---

func _on_message(text: String) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0
	_message_time = 3.0


## Texts that were put together from parts do not change by themselves.
func _on_language() -> void:
	_fit_controls()
	_draw_belt()
	_on_goal(get_parent().story.journal)


func _on_goal(journal: Journal) -> void:
	var goal := journal.goal()
	_goal.visible = not goal["text"].is_empty()
	_goal_text.text = Texts.with_keys(tr(goal["text"]))
	_goal_count.text = "%d / %d" % [goal["have"], goal["need"]]


## The name and the health of what was hit.
func _on_hit(creature_name: String, health: float) -> void:
	_hit_mark.modulate.a = 1.0
	_foe_time = 4.0 if health > 0.0 else 1.2
	UiKit.clear(_foe)
	UiKit.panel(_foe, Rect2(-130, 46, 260, 42), UiKit.style(Color(UiKit.INK, 0.72), 10))
	UiKit.label(_foe, creature_name, Rect2(-130, 44, 260, 28), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	UiKit.panel(_foe, Rect2(-116, 73, 232, 8), UiKit.style(Color(1, 1, 1, 0.15), 4))
	UiKit.panel(_foe, Rect2(-116, 73, maxf(232.0 * health, 1.0), 8), UiKit.style(Color(0.85, 0.25, 0.22), 4))


func _on_build_mode(on: bool) -> void:
	_building = on
	_fit_controls()


## Keys: the vitals stand at the bottom and the keys are written on the screen.
## Phone: the thumbs need the bottom, so the vitals move to the top.
func _fit_controls() -> void:
	var touch: bool = Controls.touch
	var area := TouchControls.area_of(self)
	_vitals.anchor_top = 0.0 if touch else 1.0
	_vitals.anchor_bottom = _vitals.anchor_top
	_vitals.offset_left = area.position.x if touch else 0.0
	_vitals.offset_right = _vitals.offset_left
	_vitals.offset_top = 162.0 if touch else 0.0
	_vitals.offset_bottom = _vitals.offset_top
	_day.get_parent().offset_left = area.position.x + 250.0 if touch else 0.0
	_chips.offset_top = 92.0 if touch else 0.0
	_goal.get_parent().offset_top = 92.0 if touch else 0.0
	_keys.visible = not _building and not touch
	upgrade_panel.visible = not touch
	var k := func(action: String) -> String: return Controls.key_name(action)
	_keys.text = tr("%s تصنيع   %s حقيبة   %s بناء   %s تفاعل\n%s أكل   %s شرب   %s علاج   %s كاميرا   Esc قائمة") % [
			k.call("craft_menu"), k.call("inventory"), k.call("build_open"), k.call("interact"),
			k.call("eat_food"), k.call("drink_water"), k.call("heal"), k.call("toggle_camera")]
	_build_keys.text = tr("%s (استمر بالضغط): القطع      %s: تدوير      %s: إنهاء") % [k.call("interact"), k.call("turn_piece"), k.call("build_open")]
	_drawn = ""
	_draw_belt()


func _on_vitals(thirst: float, stamina: float, temperature: float) -> void:
	thirst_bar.value = thirst
	stamina_bar.value = stamina
	temperature_bar.value = temperature


func _on_piece_selected(id: String) -> void:
	_piece = id
	_draw_name()


func _on_build_hint(text: String, ok: bool) -> void:
	_hint.visible = not text.is_empty()
	_hint_text.text = text
	_hint_text.add_theme_color_override("font_color", UiKit.GOOD if ok else UiKit.BAD)


func _on_target(node: Node3D, has_hammer: bool) -> void:
	_target = node
	_has_hammer = has_hammer


func _refresh_counts() -> void:
	UiKit.clear(_chips)
	var x := -16.0
	for id in COUNTED:
		if Inventory.count(id) <= 0:
			continue
		x -= 100.0
		UiKit.panel(_chips, Rect2(x, 12, 94, 30), UiKit.style(Color(UiKit.INK, 0.72), 15))
		UiKit.icon(_chips, ItemIcons.item(id), Rect2(x + 62, 13, 28, 28))
		UiKit.label(_chips, str(Inventory.count(id)), Rect2(x + 4, 12, 58, 30), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
		x -= 6.0


# --- what the player looks at ---

func _draw_target() -> void:
	var node: Node3D = _target if is_instance_valid(_target) else null
	var prompt: String = node.prompt() if node != null and node.has_method("prompt") else ""
	_prompt.text = prompt if prompt.is_empty() or Controls.touch else "%s — %s" % [Controls.key_name("interact"), prompt]
	var piece := node if node != null and (node.has_method("set_tier") or node is Fixture and node.health < node.max_health) else null
	# Redraw only when something on it changed.
	var state := "" if piece == null else "%s/%s/%d/%s/%s" % [piece.get_instance_id(), piece.get("tier"), piece.health,
			_has_hammer, Inventory.list_items().hash()]
	if state == _drawn:
		return
	_drawn = state
	UiKit.clear(_tag)
	UiKit.clear(upgrade_panel)
	if piece == null:
		return
	if piece is Fixture:
		_draw_damage(piece)
		return
	UiKit.panel(_tag, Rect2(-115, -150, 230, 60), UiKit.style(Color(UiKit.INK, 0.80), 12))
	UiKit.label(_tag, piece.title(), Rect2(-115, -148, 230, 32), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	UiKit.panel(_tag, Rect2(-95, -112, 190, 12), UiKit.style(Color(1, 1, 1, 0.15), 6))
	UiKit.panel(_tag, Rect2(-95, -112, 190 * clampf(piece.health / piece.max_health, 0.04, 1.0), 12), UiKit.style(Color(0.40, 0.80, 0.42), 6))
	if _has_hammer:
		var text := tr("%s ترقية أو إصلاح      %s هدم") % [Controls.key_name("upgrade_build"), Controls.key_name("demolish")]
		if Controls.touch:
			text = _next_step(piece)[0]
		UiKit.label(_tag, text, Rect2(-150, -88, 300, 26), 19 if Controls.touch else 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, false, 6)
		_draw_upgrades(piece)


## A fence or a bench that was hit: how much is left of it.
func _draw_damage(thing: Fixture) -> void:
	UiKit.panel(_tag, Rect2(-115, -150, 230, 60), UiKit.style(Color(UiKit.INK, 0.80), 12))
	UiKit.label(_tag, thing.title(), Rect2(-115, -148, 230, 32), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	UiKit.panel(_tag, Rect2(-95, -112, 190, 12), UiKit.style(Color(1, 1, 1, 0.15), 6))
	UiKit.panel(_tag, Rect2(-95, -112, 190 * clampf(thing.health / thing.max_health, 0.04, 1.0), 12), UiKit.style(Color(0.85, 0.52, 0.25), 6))
	if _has_hammer:
		UiKit.label(_tag, "%s — %s" % [Controls.hint("upgrade_build"), tr("إصلاح: %s") % Texts.cost(Builder.FIXTURE_REPAIR)],
				Rect2(-150, -88, 300, 26), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, false, 6)


func _draw_upgrades(piece: Node3D) -> void:
	var root := upgrade_panel
	var now := BuildRules.tier_index(piece.tier)
	UiKit.panel(root, Rect2(20, -262, 320, 460), UiKit.style(UiKit.PANEL, 16, UiKit.LINE, 2))
	UiKit.label(root, "الترقية", Rect2(34, -256, 292, 40), 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	for i in BuildRules.tiers().size():
		var id: String = BuildRules.tiers()[i]["tier"]
		var next: bool = i == now + 1
		var y := -212 + i * 70
		var row := UiKit.panel(root, Rect2(34, y, 292, 64), UiKit.style(Color(UiKit.ACCENT, 0.22), 12, UiKit.ACCENT, 3)
				if next else UiKit.style(Color(1, 1, 1, 0.06), 12))
		UiKit.icon(row, ItemIcons.piece("wall", id), Rect2(226, 2, 60, 60))
		UiKit.label(row, tr(Texts.TIERS[id]), Rect2(110, 2, 112, 34), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
		var cost := BuildRules.tier_cost(id)
		var note := "مبني" if i < now else ("المستوى الحالي" if i == now else Texts.cost(cost))
		UiKit.label(row, note, Rect2(80, 34, 142, 24), 13, UiKit.GOOD if i <= now or _can_pay(cost) else UiKit.BAD, HORIZONTAL_ALIGNMENT_RIGHT)
		UiKit.label(row, tr("صحة\n%d") % int(BuildRules.max_health(id)), Rect2(6, 0, 66, 64), 13, UiKit.SOFT)
	var step := _next_step(piece)
	UiKit.panel(root, Rect2(34, 142, 292, 46), UiKit.style(Color(1, 1, 1, 0.12), 12))
	UiKit.label(root, step[0], Rect2(34, 141, 292, 46), 16, UiKit.GOOD if step[1] else UiKit.BAD, HORIZONTAL_ALIGNMENT_CENTER, true)


## What the hammer would do now: [text, can be paid].
func _next_step(piece: Node3D) -> Array:
	var now := BuildRules.tier_index(piece.tier)
	var key := "" if Controls.touch else Controls.key_name("upgrade_build") + " "
	var text := "هذا أقوى مستوى"
	var good := true
	if piece.health < piece.max_health:
		var cost := BuildRules.repair_cost(piece.tier)
		text = key + tr("إصلاح مجاني") if cost.is_empty() else key + tr("إصلاح: %s") % Texts.cost(cost)
		good = _can_pay(cost)
	elif now + 1 < BuildRules.tiers().size():
		var missing := {}
		var cost := BuildRules.tier_cost(BuildRules.next_tier(piece.tier))
		for item in cost:
			if Inventory.count(item) < cost[item]:
				missing[item] = cost[item] - Inventory.count(item)
		good = missing.is_empty()
		text = tr("ينقصك %s") % Texts.cost(missing)
		if good:
			text = tr("الترقية: %s") % Texts.cost(cost) if Controls.touch else key + "ترقية الآن"
	return [text, good]


func _can_pay(cost: Dictionary) -> bool:
	for item in cost:
		if not Inventory.has(item, cost[item]):
			return false
	return true
