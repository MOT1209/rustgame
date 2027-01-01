class_name UiKit
extends RefCounted
## Small helpers, so every screen has the same look.

const BOLD := preload("res://assets/ui/font_bold.tres")
const ACCENT := Color(0.98, 0.62, 0.24)
const INK := Color(0.07, 0.08, 0.11)
const PANEL := Color(0.09, 0.10, 0.14, 0.94)
const SOFT := Color(0.78, 0.80, 0.86)
const GOOD := Color(0.52, 0.88, 0.55)
const BAD := Color(0.95, 0.52, 0.45)
const LINE := Color(1, 1, 1, 0.10)


static func style(color: Color, radius := 8, border := Color.TRANSPARENT, width := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(width)
	return s


## A point on the screen edge; children are placed relative to it.
static func anchor(parent: Node, x: float, y: float) -> Control:
	var c := Control.new()
	c.anchor_left = x
	c.anchor_right = x
	c.anchor_top = y
	c.anchor_bottom = y
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c


static func panel(parent: Node, r: Rect2, box: StyleBox) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box)
	parent.add_child(p)
	return p


static func label(parent: Node, text: String, r: Rect2, size := 16, color := Color.WHITE,
		align := HORIZONTAL_ALIGNMENT_CENTER, bold := false, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if bold:
		l.add_theme_font_override("font", BOLD)
	# Cairo has tall lines; a label that is too low would push its text down.
	var tall := maxf(r.size.y, ceilf(size * 1.9) * (text.count("\n") + 1))
	l.position = Vector2(r.position.x, r.position.y - (tall - r.size.y) * 0.5)
	l.size = Vector2(r.size.x, tall)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text_direction = Control.TEXT_DIRECTION_RTL if Settings.language == "ar" else Control.TEXT_DIRECTION_LTR
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", outline)
	parent.add_child(l)
	return l


## A flat button. Other controls can be drawn on top of it.
static func button(parent: Node, r: Rect2, box: StyleBoxFlat, action: Callable, text := "", size := 18, color := Color.WHITE) -> Button:
	var b := Button.new()
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_NONE
	b.text = text
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(state, color)
	var hover := box.duplicate() as StyleBoxFlat
	hover.bg_color = box.bg_color.lerp(Color.WHITE, 0.10)
	hover.bg_color.a = minf(1.0, box.bg_color.a + 0.05)
	b.add_theme_stylebox_override("normal", box)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", box)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


static func icon(parent: Node, texture: Texture2D, r: Rect2, dim := false) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE  # first, or the picture sets the size
	t.texture = texture
	t.position = r.position
	t.size = r.size
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if dim:
		t.modulate = Color(0.55, 0.55, 0.62, 0.75)
	parent.add_child(t)
	return t


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
