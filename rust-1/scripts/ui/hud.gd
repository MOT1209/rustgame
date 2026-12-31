extends CanvasLayer
## HUD (Phase 6). Health/hunger bars, resource counts, build bar,
## messages, crosshair and inventory panel. Driven by GameEvents.

const Items := preload("res://scripts/core/items.gd")

## The counters above the bars; the bag (T) lists everything.
const COUNTED := ["wood", "stone", "iron", "sulfur", "scrap", "canned_food", "water", "bandage", "syringe"]

var _message_time := 0.0

@onready var health_bar: ProgressBar = $StatsPanel/HealthBar
@onready var hunger_bar: ProgressBar = $StatsPanel/HungerBar
@onready var thirst_bar: ProgressBar = $StatsPanel/ThirstBar
@onready var stamina_bar: ProgressBar = $StatsPanel/StaminaBar
@onready var temperature_bar: ProgressBar = $StatsPanel/TemperatureBar
@onready var counts_label: Label = $CountsLabel
@onready var message_label: Label = $MessageLabel
@onready var slot_labels: Array = [
	$BuildBar/Slot1,
	$BuildBar/Slot2,
	$BuildBar/Slot3,
]
@onready var build_bar: Control = $BuildBar
@onready var inventory_panel: PanelContainer = $InventoryPanel
@onready var inventory_label: Label = $InventoryPanel/InventoryLabel

func _ready() -> void:
	_style_bar(health_bar, Color(0.8, 0.2, 0.2), "Health")
	_style_bar(hunger_bar, Color(0.8, 0.5, 0.1), "Hunger")
	_style_bar(thirst_bar, Color(0.15, 0.5, 0.85), "Thirst")
	_style_bar(stamina_bar, Color(0.2, 0.6, 0.3), "Stamina")
	_style_bar(temperature_bar, Color(0.75, 0.35, 0.2), "Warmth")
	GameEvents.message_shown.connect(_on_message)
	GameEvents.player_health_changed.connect(_on_health)
	GameEvents.player_hunger_changed.connect(_on_hunger)
	GameEvents.player_vitals_changed.connect(_on_vitals)
	GameEvents.build_tier_changed.connect(_on_build_tier)
	GameEvents.build_mode_changed.connect(func(active: bool) -> void: build_bar.visible = active)
	GameEvents.day_changed.connect(func(day: int) -> void: $DayLabel.text = "Day %d" % day)
	build_bar.visible = false
	_style_panels()
	GameEvents.inventory_changed.connect(_refresh_counts)
	Inventory.changed.connect(_refresh_counts)
	_refresh_counts()
	_on_build_tier("Wall")

func _style_panels() -> void:
	var dark := StyleBoxFlat.new()
	dark.bg_color = Color(0.07, 0.08, 0.10, 0.62)
	dark.set_corner_radius_all(6)
	dark.set_content_margin_all(10)
	$StatsBack.add_theme_stylebox_override("panel", dark)
	inventory_panel.add_theme_stylebox_override("panel", dark)
	for label: Label in [message_label, $HintLabel, $DayLabel, $Crosshair, counts_label] + slot_labels:
		label.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.85))
		label.add_theme_constant_override("outline_size", 5)

func _style_bar(bar: ProgressBar, color: Color, caption: String) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.6)
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", 11)
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.offset_left = 8.0
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(label)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		inventory_panel.visible = not inventory_panel.visible
		if inventory_panel.visible:
			_refresh_inventory_panel()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time <= 0.0:
			message_label.modulate.a = 0.0

func _on_message(text: String) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0
	_message_time = 3.0

func _on_health(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current

func _on_hunger(current: float, maximum: float) -> void:
	hunger_bar.max_value = maximum
	hunger_bar.value = current

func _on_vitals(thirst: float, stamina: float, temperature: float) -> void:
	thirst_bar.value = thirst
	stamina_bar.value = stamina
	temperature_bar.value = temperature

func _on_build_tier(tier: String) -> void:
	var names := ["Wall", "Tent", "Bonfire"]
	for i in slot_labels.size():
		var label: Label = slot_labels[i]
		if names[i] == tier:
			label.modulate = Color(1, 1, 0.4)
		else:
			label.modulate = Color(1, 1, 1, 0.75)

func _refresh_counts() -> void:
	var parts: PackedStringArray = []
	for item in COUNTED:
		if Inventory.count(item) > 0:
			parts.append("%s %d" % [Items.display_name(item), Inventory.count(item)])
	counts_label.text = "   ".join(parts)
	if inventory_panel.visible:
		_refresh_inventory_panel()

func _refresh_inventory_panel() -> void:
	var lines: PackedStringArray = []
	for item in Inventory.list_items():
		lines.append("%s: %d" % [Items.display_name(item["id"]), item["count"]])
	if lines.is_empty():
		lines.append("Your bag is empty.")
	lines.append("Slots: %d/%d" % [Inventory.used_slots(), Inventory.capacity])
	inventory_label.text = "\n".join(lines)
