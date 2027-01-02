class_name SlotView
extends Button
## One slot of an inventory on the screen: picture, amount, how worn it is, and
## the number key on the belt. In the menu it can be clicked, dragged and dropped on.

const MARK := Color(0.98, 0.62, 0.24)

var inv: SlotInventory
var slot := 0
## Gets slot_clicked, slot_quick and slot_dropped. Null = only a picture (HUD).
var menu: Object


static func make(parent: Node, r: Rect2, of: SlotInventory, number: int, marked := false, owner_menu: Object = null) -> SlotView:
	var v := SlotView.new()
	v.inv = of
	v.slot = number
	v.menu = owner_menu
	v.position = r.position
	v.size = r.size
	v.focus_mode = Control.FOCUS_NONE
	v.mouse_filter = Control.MOUSE_FILTER_STOP if owner_menu else Control.MOUSE_FILTER_IGNORE
	var item := of.at(number)
	var clear := UiKit.INK if owner_menu == null else Color.WHITE
	var plain := UiKit.style(Color(clear, 0.62 if owner_menu == null else (0.03 if item.is_empty() else 0.08)), 10, Color(1, 1, 1, 0.14), 1)
	var box := UiKit.style(Color(MARK, 0.30), 10, MARK, 3) if marked else plain
	for state in ["normal", "hover", "pressed", "disabled"]:
		v.add_theme_stylebox_override(state, box)
	parent.add_child(v)
	if not item.is_empty():
		v._show_item(item)
	if number < of.belt:
		UiKit.label(v, str(number + 1), Rect2(6, 1, 20, 22), 13, UiKit.SOFT, HORIZONTAL_ALIGNMENT_LEFT, true, 4)
	return v


func _show_item(item: Dictionary) -> void:
	var named := menu != null and size.y >= 72.0  # the HUD writes the name above the belt
	var under := 22.0 if named else 0.0
	var side := minf(size.x, size.y - under) - 12.0
	UiKit.icon(self, ItemIcons.item(item["id"]), Rect2(Vector2(size.x - side, size.y - under - side) * 0.5, Vector2(side, side)))
	if named:
		UiKit.label(self, Texts.item(item["id"]), Rect2(0, size.y - 25, size.x, 22), 13)
	if item["count"] > 1:
		UiKit.label(self, str(item["count"]), Rect2(0, size.y - 25 - under, size.x - 7, 23), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true, 6) \
				.text_direction = Control.TEXT_DIRECTION_LTR

	var good := Weapons.condition(item)
	if good < 1.0:
		var tall := size.y - 12.0
		UiKit.panel(self, Rect2(size.x - 9, 6, 5, tall), UiKit.style(Color(0, 0, 0, 0.55), 2))
		UiKit.panel(self, Rect2(size.x - 9, 6 + tall * (1.0 - good), 5, maxf(tall * good, 2.0)), UiKit.style(UiKit.GOOD if good > 0.35 else UiKit.BAD, 2))


func _pressed() -> void:
	if menu:
		menu.slot_clicked(inv, slot)


func _gui_input(event: InputEvent) -> void:
	if menu and event is InputEventMouseButton and event.pressed \
			and (event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and event.double_click)):
		accept_event()
		menu.slot_quick(inv, slot)


func _get_drag_data(_at: Vector2) -> Variant:
	var item := inv.at(slot)
	if menu == null or item.is_empty():
		return null
	var ghost := Control.new()
	ghost.z_index = 50
	UiKit.icon(ghost, ItemIcons.item(item["id"]), Rect2(size * -0.5, size))
	set_drag_preview(ghost)
	return {"inv": inv, "slot": slot, "half": Input.is_key_pressed(KEY_SHIFT)}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return menu != null and data is Dictionary and data.get("inv") is SlotInventory


func _drop_data(_at: Vector2, data: Variant) -> void:
	menu.slot_dropped(data["inv"], data["slot"], inv, slot, data["half"])
