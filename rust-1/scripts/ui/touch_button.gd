class_name TouchButton
extends Control
## One round phone button. Only draws; TouchControls decides what a finger does.

const PICTURES := {"inventory": "wooden_box", "craft_menu": "stone_hatchet", "build_open": "building_plan",
		"upgrade_build": "hammer", "pieces": "building_plan"}
const GLYPHS := {"sprint": "run", "jump": "jump", "crouch": "crouch", "interact": "hand", "demolish": "x", "build_exit": "x",
		"turn_piece": "turn", "pause": "pause", "attack": "ok"}
const COLORS := {"interact": Color(0.75, 0.42, 0.10), "upgrade_build": Color(0.75, 0.42, 0.10),
		"demolish": Color(0.55, 0.16, 0.14), "build_exit": Color(0.55, 0.16, 0.14)}

var id := ""
var radius := 40.0
var caption := ""
var picture: Texture2D
var down := false
var marked := false  # chosen in the editor
var knob := Vector2.ZERO  # the stick only


static func make(parent: Node, button: String) -> TouchButton:
	var b := TouchButton.new()
	b.id = button
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.caption = "" if button in ["stick", "sprint", "pause", "crouch"] else Controls.BUTTONS[button]["name"]
	if PICTURES.has(button):
		b.picture = ItemIcons.item(PICTURES[button])
	parent.add_child(b)
	return b


func put(at: Vector2, r: float) -> void:
	radius = r
	position = at


func covers(point: Vector2) -> bool:
	return visible and point.distance_to(position) <= radius * 1.12


func _draw() -> void:
	var line := UiKit.ACCENT if marked or (down and id != "stick") else Color(1, 1, 1, 0.8)
	if id == "stick":
		draw_circle(Vector2.ZERO, radius, Color(1, 1, 1, 0.16), true, -1.0, true)
		draw_circle(Vector2.ZERO, radius, line, false, 3.0, true)
		draw_circle(knob, radius * 0.45, Color(1, 1, 1, 0.85), true, -1.0, true)
		return
	var color: Color = COLORS.get(id, UiKit.INK)
	if id == "attack" and picture == null:
		color = Color(0.16, 0.55, 0.28)
	draw_circle(Vector2.ZERO, radius, Color(color.lightened(0.25) if down else color, 0.85), true, -1.0, true)
	draw_circle(Vector2.ZERO, radius, line, false, 5.0 if marked else 3.0, true)
	var up := Vector2(0, -radius * 0.16) if not caption.is_empty() else Vector2.ZERO
	if picture != null:
		var half := Vector2.ONE * radius * 0.72
		draw_texture_rect(picture, Rect2(up - half, half * 2.0), false)
	else:
		_glyph(GLYPHS.get(id, "ok"), up, radius * 0.56)
	if not caption.is_empty():
		_text(caption, Vector2(0, radius * 0.72), int(clampf(radius * 0.36, 15, 26)))


func _text(text: String, at: Vector2, font_size: int) -> void:
	var wide := UiKit.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var from := at + Vector2(-wide * 0.5, 0)
	draw_string_outline(UiKit.BOLD, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 7, UiKit.INK)
	draw_string(UiKit.BOLD, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)


func _glyph(kind: String, c: Vector2, r: float) -> void:
	var w := r * 0.20
	var white := Color.WHITE
	match kind:
		"jump":
			draw_line(c + Vector2(0, r * 0.65), c - Vector2(0, r * 0.6), white, w, true)
			draw_polyline([c + Vector2(-r * 0.5, -r * 0.1), c - Vector2(0, r * 0.68), c + Vector2(r * 0.5, -r * 0.1)], white, w, true)
		"crouch":
			draw_line(c - Vector2(0, r * 0.65), c + Vector2(0, r * 0.3), white, w, true)
			draw_polyline([c + Vector2(-r * 0.45, -r * 0.12), c + Vector2(0, r * 0.38), c + Vector2(r * 0.45, -r * 0.12)], white, w, true)
			draw_line(c + Vector2(-r * 0.6, r * 0.68), c + Vector2(r * 0.6, r * 0.68), white, w, true)
		"run":
			for k in [0.0, 0.55]:
				draw_polyline([c + Vector2(-r * 0.55, r * (0.45 - k)), c + Vector2(0, -r * (0.05 + k)), c + Vector2(r * 0.55, r * (0.45 - k))], white, w, true)
		"x":
			draw_line(c - Vector2(r, r) * 0.5, c + Vector2(r, r) * 0.5, white, w, true)
			draw_line(c + Vector2(-r, r) * 0.5, c + Vector2(r, -r) * 0.5, white, w, true)
		"ok":
			draw_polyline([c + Vector2(-r * 0.6, 0), c + Vector2(-r * 0.12, r * 0.48), c + Vector2(r * 0.65, -r * 0.48)], white, w * 1.2, true)
		"pause":
			for s in [-1.0, 1.0]:
				draw_line(c + Vector2(s * r * 0.28, -r * 0.5), c + Vector2(s * r * 0.28, r * 0.5), white, w * 1.3, true)
		"turn":
			draw_arc(c, r * 0.55, 0.3, 5.3, 32, white, w, true)
			var e := c + Vector2.from_angle(5.3) * r * 0.55
			draw_colored_polygon([e + Vector2(r * 0.38, r * 0.12), e + Vector2(-r * 0.22, r * 0.22), e + Vector2(r * 0.12, -r * 0.38)], white)
		"hand":
			draw_circle(c + Vector2(0, r * 0.22), r * 0.38, white, true, -1.0, true)
			for k in 4:
				draw_line(c + Vector2(-r * 0.29 + k * r * 0.19, r * 0.1),
						c + Vector2(-r * 0.33 + k * r * 0.22, -r * (0.60 if k in [1, 2] else 0.45)), white, w * 0.75, true)
			draw_line(c + Vector2(r * 0.25, r * 0.3), c + Vector2(r * 0.62, -r * 0.05), white, w * 0.8, true)
