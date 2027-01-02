extends CanvasLayer
## The map (M) and the compass at the top. Both need the item from the bag.

const Terrain := preload("res://scripts/world/terrain.gd")
const PIXELS := 180
const HALF := 140.0  # metres from the middle to the edge of the map
const SIDE := 600.0
const WIDE := 340.0  # of the compass
const DIRECTIONS := [["ش", 0.0], ["ش ق", 45.0], ["ق", 90.0], ["ج ق", 135.0], ["ج", 180.0], ["ج غ", 225.0], ["غ", 270.0], ["ش غ", 315.0]]
const SEA := Color(0.20, 0.50, 0.66)
const ROAD := Color(0.42, 0.42, 0.45)

var is_open := false

var _root: Control
var _picture: ImageTexture
var _me: Label
var _compass: Control
var _marks: Array[Label] = []

@onready var world: Node3D = get_parent()


func _ready() -> void:
	layer = 2
	_root = UiKit.anchor(self, 0.5, 0.5)
	_build_compass()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_map"):
		get_viewport().set_input_as_handled()
		if is_open:
			close()
		elif Inventory.has("map"):
			open()
		else:
			GameEvents.show_message(tr("تحتاج خريطة. اصنعها من القماش والخشب"))


func _input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	is_open = true
	if _picture == null:
		_picture = _paint()
	UiKit.panel(_root, Rect2(-SIDE * 0.5 - 14, -SIDE * 0.5 - 14, SIDE + 28, SIDE + 28), UiKit.style(Color(0.42, 0.30, 0.19), 14))
	UiKit.icon(_root, _picture, Rect2(-SIDE * 0.5, -SIDE * 0.5, SIDE, SIDE))
	_mark(world.STATION, "محطة الوقود")
	_mark(Story.MINE, "المنجم")
	_mark(Story.TOWER, "برج الراديو")
	for kind in Outposts.PLACES:
		if not Outposts.PLACES[kind]["name"].is_empty():
			_mark(Outposts.PLACES[kind]["at"], Outposts.PLACES[kind]["name"])
	_mark(Story.TRADER, "التاجر")
	_mark(Story.WRECK, "السفينة")
	for node: Node3D in world.structures():
		if node.get_meta("structure") in ["Bed", "Bag"]:
			_mark(Vector2(node.position.x, node.position.z), "سريرك" if node.get_meta("structure") == "Bed" else "حقيبتك المفقودة", UiKit.GOOD)
	_me = UiKit.label(_root, "▲", Rect2(-20, -20, 40, 40), 26, Color(1.0, 0.25, 0.2), HORIZONTAL_ALIGNMENT_CENTER, true, 8)
	_me.pivot_offset = _me.size * 0.5


func close() -> void:
	is_open = false
	_me = null
	UiKit.clear(_root)


func _spot(at: Vector2) -> Vector2:
	return at / HALF * SIDE * 0.5


func _mark(at: Vector2, text: String, color := Color.WHITE) -> void:
	var spot := _spot(at)
	UiKit.panel(_root, Rect2(spot - Vector2(5, 5), Vector2(10, 10)), UiKit.style(color, 5, UiKit.INK, 2))
	UiKit.label(_root, text, Rect2(spot + Vector2(-90, 8), Vector2(180, 22)), 15, color, HORIZONTAL_ALIGNMENT_CENTER, true, 7)


func _paint() -> ImageTexture:
	var image := Image.create(PIXELS, PIXELS, false, Image.FORMAT_RGB8)
	for py in PIXELS:
		for px in PIXELS:
			var x := (px / float(PIXELS) * 2.0 - 1.0) * HALF
			var z := (py / float(PIXELS) * 2.0 - 1.0) * HALF
			var h: float = world.terrain.height_at(x, z)
			var color: Color = world.terrain.color_at(x, z, h).lightened(0.12)
			if h < 0.15:
				color = SEA.darkened(clampf(-h * 0.05, 0.0, 0.3))
			elif absf(Terrain.road_offset(x, z)) < 3.5:
				color = ROAD
			elif h < 1.4:
				color = Color(0.86, 0.78, 0.56)
			else:  # light from the north-west, so the mountains stand out
				color = color.darkened(clampf((world.terrain.height_at(x - 2.0, z - 2.0) - h) * 0.12, -0.25, 0.35))
			image.set_pixel(px, py, color)
	return ImageTexture.create_from_image(image)


func _process(_delta: float) -> void:
	_compass.visible = Inventory.has("compass") and world.menu.mode.is_empty() and not is_open
	var turn := -rad_to_deg(world.player.rotation.y)
	if _compass.visible:
		for i in _marks.size():
			var off := wrapf(DIRECTIONS[i][1] - turn, -180.0, 180.0)
			_marks[i].position.x = off / 90.0 * WIDE * 0.5 - 30.0
			_marks[i].visible = absf(off) < 84.0
	if is_open:
		var at: Vector3 = world.player.global_position
		_me.position = _spot(Vector2(at.x, at.z)) - _me.size * 0.5
		_me.rotation = deg_to_rad(turn)


func _build_compass() -> void:
	_compass = UiKit.anchor(self, 0.5, 0.0)
	UiKit.panel(_compass, Rect2(-WIDE * 0.5, 8, WIDE, 30), UiKit.style(Color(UiKit.INK, 0.5), 15))
	UiKit.panel(_compass, Rect2(-1, 6, 2, 34), UiKit.style(UiKit.ACCENT))
	for entry in DIRECTIONS:
		_marks.append(UiKit.label(_compass, entry[0], Rect2(0, 8, 60, 30), 15, UiKit.BAD if entry[1] == 0.0 else Color.WHITE,
				HORIZONTAL_ALIGNMENT_CENTER, true))
