class_name BuildWheel
extends CanvasLayer
## The round menu of the building pieces. Computer: hold the interact button,
## move the mouse, let go. Phone: open it with a button and touch a piece.

const OUTER := 222.0
const INNER := 84.0
const LIFT := 36.0  # above the middle, so the belt stays readable
const DEAD := 42.0  # around the middle nothing is chosen

var ids: Array = []
var chosen := -1
var _aim := Vector2.ZERO
var _face: Control


func _ready() -> void:
	layer = 4
	visible = false
	_face = UiKit.anchor(self, 0.5, 0.5)
	_face.offset_top = -LIFT
	_face.offset_bottom = -LIFT
	_face.draw.connect(_paint)


func open(pieces: Array, now: String) -> void:
	ids = pieces
	chosen = ids.find(now)
	_aim = Vector2.ZERO
	visible = true
	_face.queue_redraw()


func close() -> void:
	visible = false


## The mouse moved by this much.
func push(by: Vector2) -> void:
	_aim = (_aim + by).limit_length(120.0)
	point(_aim)


## A finger on the screen.
func touch(at: Vector2) -> void:
	point(at - _face.global_position)


## Looks at a place, measured from the middle of the wheel.
func point(at: Vector2) -> void:
	if at.length() >= DEAD:
		chosen = posmod(roundi((at.angle() + PI * 0.5) / (TAU / ids.size())), ids.size())
	_face.queue_redraw()


func piece() -> String:
	return ids[chosen] if chosen >= 0 else ""


func _paint() -> void:
	var step := TAU / ids.size()
	for i in ids.size():
		var middle := -PI * 0.5 + i * step
		var on := i == chosen
		var shape := PackedVector2Array()
		for k in 13:
			shape.append(Vector2.from_angle(middle + step * (k / 12.0 - 0.5) * 0.965) * (OUTER + (10.0 if on else 0.0)))
		for k in 13:
			shape.append(Vector2.from_angle(middle + step * (0.5 - k / 12.0) * 0.965) * INNER)
		_face.draw_colored_polygon(shape, Color(UiKit.ACCENT, 0.88) if on else Color(UiKit.INK, 0.80))
		var at := Vector2.from_angle(middle) * 157.0
		_face.draw_texture_rect(ItemIcons.piece(ids[i]), Rect2(at - Vector2(36, 46), Vector2(72, 72)), false)
		_text(_name_of(ids[i]), at + Vector2(0, 42), 15, UiKit.INK if on else Color.WHITE)
	_face.draw_circle(Vector2.ZERO, INNER - 7.0, Color(UiKit.INK, 0.90))
	if chosen >= 0:
		_text(_name_of(piece()), Vector2(0, -4), 20, Color.WHITE)
		_text(_cost_of(piece()), Vector2(0, 26), 16, UiKit.ACCENT)


static func _name_of(id: String) -> String:
	return Texts.item(id) if not BuildRules.PIECES.has(id) else TranslationServer.translate(BuildRules.PIECES[id]["name"])


static func _cost_of(id: String) -> String:
	return Texts.cost(load("res://scripts/player/builder.gd").cost_of(id))


func _text(text: String, at: Vector2, points: int, color: Color) -> void:
	var wide := UiKit.BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	_face.draw_string(UiKit.BOLD, at - Vector2(wide * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)
