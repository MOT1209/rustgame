extends CanvasLayer
## The game screen: vital bars, materials, messages, build bar, upgrade panel.
## Driven by GameEvents only.

const Builder := preload("res://scripts/player/builder.gd")

const COUNTED := ["wood", "stone", "iron", "cloth", "frag"]
const CARD := 116.0

var health_bar: ProgressBar
var hunger_bar: ProgressBar
var thirst_bar: ProgressBar
var stamina_bar: ProgressBar
var temperature_bar: ProgressBar
var message_label: Label
var build_bar: Control
var upgrade_panel: Control

var _day: Label
var _keys: Label
var _vitals: Control
var _prompt: Label
var _chips: Control
var _hint: Panel
var _hint_text: Label
var _cards: Dictionary = {}
var _tag: Control
var _target: Node3D
var _has_hammer := false
var _drawn := ""
var _message_time := 0.0


func _ready() -> void:
	_build_bars()
	_build_texts()
	_build_build_bar()
	upgrade_panel = UiKit.anchor(self, 0.0, 0.5)
	_tag = UiKit.anchor(self, 0.5, 0.5)
	GameEvents.message_shown.connect(_on_message)
	GameEvents.player_health_changed.connect(func(now: float, _most: float) -> void: health_bar.value = now)
	GameEvents.player_hunger_changed.connect(func(now: float, _most: float) -> void: hunger_bar.value = now)
	GameEvents.player_vitals_changed.connect(_on_vitals)
	GameEvents.day_changed.connect(func(day: int) -> void: _day.text = "اليوم %d" % day)
	GameEvents.build_mode_changed.connect(_on_build_mode)
	GameEvents.build_tier_changed.connect(_on_piece_selected)
	GameEvents.build_hint_changed.connect(_on_build_hint)
	GameEvents.target_changed.connect(_on_target)
	Inventory.changed.connect(_refresh_counts)
	_refresh_counts()
	_on_piece_selected("wall")


func _process(delta: float) -> void:
	if _message_time > 0.0:
		_message_time -= delta
		message_label.modulate.a = clampf(_message_time * 2.0, 0.0, 1.0)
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
	var middle := UiKit.anchor(self, 0.5, 0.5)
	UiKit.panel(middle, Rect2(-2, -2, 4, 4), UiKit.style(Color(1, 1, 1, 0.9), 2, Color(0, 0, 0, 0.5), 1))
	_prompt = UiKit.label(middle, "", Rect2(-200, 26, 400, 30), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true, 7)
	message_label = UiKit.label(middle, "", Rect2(-420, 112, 840, 36), 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true, 8)
	message_label.modulate.a = 0.0

	var left := UiKit.anchor(self, 0.0, 0.0)
	UiKit.panel(left, Rect2(16, 12, 96, 30), UiKit.style(Color(UiKit.INK, 0.72), 15))
	_day = UiKit.label(left, "اليوم 1", Rect2(16, 12, 96, 30), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	_chips = UiKit.anchor(self, 1.0, 0.0)

	var corner := UiKit.anchor(self, 1.0, 1.0)
	_keys = UiKit.label(corner, "C تصنيع   T حقيبة   Q بناء   E تفاعل\nF أكل   R شرب   B علاج   V كاميرا   Esc قائمة",
			Rect2(-460, -64, 446, 52), 14, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, false, 6)

	var top := UiKit.anchor(self, 0.5, 0.0)
	_hint = UiKit.panel(top, Rect2(-190, 58, 380, 40), UiKit.style(Color(UiKit.INK, 0.80), 20))
	_hint_text = UiKit.label(_hint, "", Rect2(0, 0, 380, 40), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	_hint.visible = false


func _build_build_bar() -> void:
	build_bar = UiKit.anchor(self, 0.5, 1.0)
	build_bar.visible = false
	var total := Builder.BAR.size() * CARD
	UiKit.panel(build_bar, Rect2(-total * 0.5 - 10, -170, total + 20, 158), UiKit.style(UiKit.PANEL, 16, UiKit.LINE, 2))
	for i in Builder.BAR.size():
		var id: String = Builder.BAR[i]
		var x := total * 0.5 - CARD * (i + 1) + 4  # from right to left
		var card := UiKit.panel(build_bar, Rect2(x, -162, CARD - 8, 142), UiKit.style(Color(1, 1, 1, 0.06), 12))
		UiKit.icon(card, ItemIcons.piece(id), Rect2(12, 2, 84, 84))
		UiKit.label(card, Builder.name_of(id), Rect2(0, 84, CARD - 8, 26), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
		UiKit.label(card, Texts.cost(Builder.cost_of(id)), Rect2(0, 110, CARD - 8, 24), 13, Color(0.88, 0.74, 0.56))
		UiKit.panel(card, Rect2(CARD - 32, 6, 20, 20), UiKit.style(Color(1, 1, 1, 0.16), 5))
		UiKit.label(card, str(i + 1), Rect2(CARD - 32, 5, 20, 20), 12)
		_cards[id] = card
	UiKit.label(build_bar, "R تدوير      Q خروج من البناء", Rect2(-220, -204, 440, 28), 14, Color.WHITE,
			HORIZONTAL_ALIGNMENT_CENTER, false, 6)


# --- events ---

func _on_message(text: String) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0
	_message_time = 3.0


## The build bar needs the bottom edge: the vitals move up.
func _on_build_mode(on: bool) -> void:
	build_bar.visible = on
	_keys.visible = not on
	_vitals.offset_top = -168.0 if on else 0.0
	_vitals.offset_bottom = _vitals.offset_top


func _on_vitals(thirst: float, stamina: float, temperature: float) -> void:
	thirst_bar.value = thirst
	stamina_bar.value = stamina
	temperature_bar.value = temperature


func _on_piece_selected(id: String) -> void:
	for key in _cards:
		_cards[key].add_theme_stylebox_override("panel", UiKit.style(Color(UiKit.ACCENT, 0.22), 12, UiKit.ACCENT, 3)
				if key == id else UiKit.style(Color(1, 1, 1, 0.06), 12, Color(1, 1, 1, 0.06), 1))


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
	_prompt.text = node.prompt() if node != null and node.has_method("prompt") else ""
	var piece := node if node != null and node.has_method("set_tier") else null
	# Redraw only when something on it changed.
	var state := "" if piece == null else "%s/%s/%d/%s/%s" % [piece.get_instance_id(), piece.tier, piece.health,
			_has_hammer, Inventory.list_items().hash()]
	if state == _drawn:
		return
	_drawn = state
	UiKit.clear(_tag)
	UiKit.clear(upgrade_panel)
	if piece == null:
		return
	UiKit.panel(_tag, Rect2(-115, -150, 230, 60), UiKit.style(Color(UiKit.INK, 0.80), 12))
	UiKit.label(_tag, piece.title(), Rect2(-115, -148, 230, 32), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	UiKit.panel(_tag, Rect2(-95, -112, 190, 12), UiKit.style(Color(1, 1, 1, 0.15), 6))
	UiKit.panel(_tag, Rect2(-95, -112, 190 * clampf(piece.health / piece.max_health, 0.04, 1.0), 12), UiKit.style(Color(0.40, 0.80, 0.42), 6))
	if _has_hammer:
		UiKit.label(_tag, "H ترقية أو إصلاح      X هدم", Rect2(-150, -88, 300, 26), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, false, 6)
		_draw_upgrades(piece)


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
		UiKit.label(row, Texts.TIERS[id], Rect2(110, 2, 112, 34), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
		var cost := BuildRules.tier_cost(id)
		var note := "مبني" if i < now else ("المستوى الحالي" if i == now else Texts.cost(cost))
		UiKit.label(row, note, Rect2(80, 34, 142, 24), 13, UiKit.GOOD if i <= now or _can_pay(cost) else UiKit.BAD, HORIZONTAL_ALIGNMENT_RIGHT)
		UiKit.label(row, "صحة\n%d" % int(BuildRules.max_health(id)), Rect2(6, 0, 66, 64), 13, UiKit.SOFT)
	var text := "هذا أقوى مستوى"
	var good := true
	if piece.health < piece.max_health:
		var cost := BuildRules.repair_cost(piece.tier)
		text = "H إصلاح مجاني" if cost.is_empty() else "H إصلاح: %s" % Texts.cost(cost)
		good = _can_pay(cost)
	elif now + 1 < BuildRules.tiers().size():
		var missing := {}
		var cost := BuildRules.tier_cost(BuildRules.next_tier(piece.tier))
		for item in cost:
			if Inventory.count(item) < cost[item]:
				missing[item] = cost[item] - Inventory.count(item)
		good = missing.is_empty()
		text = "H ترقية الآن" if good else "ينقصك %s" % Texts.cost(missing)
	UiKit.panel(root, Rect2(34, 142, 292, 46), UiKit.style(Color(1, 1, 1, 0.12), 12))
	UiKit.label(root, text, Rect2(34, 141, 292, 46), 16, UiKit.GOOD if good else UiKit.BAD, HORIZONTAL_ALIGNMENT_CENTER, true)


func _can_pay(cost: Dictionary) -> bool:
	for item in cost:
		if not Inventory.has(item, cost[item]):
			return false
	return true
