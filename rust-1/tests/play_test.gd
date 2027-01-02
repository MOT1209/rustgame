extends SceneTree
## Headless PLAY test: opens the real world scene, presses the real keys and
## fails on ANY script error — the unit suites only cover scripts/core.
##
##   godot --headless --fixed-fps 60 --path rust-1 --script res://tests/play_test.gd
##
## The fixed step keeps the timing the same on slow and fast computers.
## Exits 0 when everything is green, 1 otherwise.

## Collects engine/script errors. GDScript errors do not change the exit code
## on their own, so without this a broken screen would still look green.
class ErrorCatcher extends Logger:
	var errors: PackedStringArray = []
	var _mutex := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		errors.append("%s:%d %s" % [file, line, rationale if not rationale.is_empty() else code])
		_mutex.unlock()

	func take() -> PackedStringArray:
		_mutex.lock()
		var out := errors.duplicate()
		errors.clear()
		_mutex.unlock()
		return out


## The parts do not depend on each other: `-- house` runs only that one.
const PARTS := {
	"wild": ["stamina", "world_edge", "gather_by_hand", "belt", "drag", "work", "animals", "weapons", "sack", "clothes", "places", "weather", "goals", "enter_cabin",
			"night", "pause", "regrow"],
	"house": ["arabic_screen", "bag", "crafting", "bag_size", "food_and_water", "death", "house", "storage", "new_pieces", "nothing_lost",
			"messages", "same_world", "save_and_continue", "menu"],
	"phone": ["keys", "touch", "touch_building", "arrange"],
	"fixes": ["locked_room", "phone_spear", "bed_gone", "lying_things", "full_bag", "drop", "built_over", "placing_limits"],
}
const SaveSystem := preload("res://scripts/core/save_system.gd")

var _part := ""
var KEY := "play_test"  # never the player's own save
var _catcher := ErrorCatcher.new()
var _failed := 0
var _passed := 0
var _world: Node
var _player: Node
var _hud: Node
var _inv: Node
var _controls: Node
var BuildRules_: Script
var _said: PackedStringArray = []


func _initialize() -> void:
	OS.add_logger(_catcher)
	for arg in OS.get_cmdline_user_args():
		_part = arg
	KEY += _part
	_run()


func _run() -> void:
	await process_frame
	_inv = root.get_node("Inventory")
	_controls = root.get_node("Controls")
	_controls.path = "user://%s_controls.cfg" % KEY  # never the player's own keys
	_controls.reset_keys()
	_controls.reset_touch()
	BuildRules_ = load("res://scripts/core/build_rules.gd")
	TranslationServer.set_locale("ar")  # most players have an Arabic phone
	root.get_node("GameEvents").message_shown.connect(func(text: String) -> void: _said.append(text))
	SaveSystem.erase(KEY)
	await _open_world()
	_no_errors("the world opens")

	for part in PARTS:
		if _part.is_empty() or _part == part:
			print("== ", part)
			if not is_instance_valid(_world) or part != PARTS.keys()[0]:
				await _open_world()
			for test in PARTS[part]:
				await call("_test_" + test)
	DirAccess.remove_absolute(_controls.path)

	print("")
	print("%s — %d passed, %d failed." % ["ALL GREEN" if _failed == 0 else "FAILED", _passed, _failed])
	quit(0 if _failed == 0 else 1)


# --- helpers ---

func _open_world() -> void:
	if is_instance_valid(_world):
		_world.free()
	_inv.reset()
	_world = load("res://scenes/world/world.tscn").instantiate()
	_world.save_key = KEY
	root.add_child(_world)
	_world.wildlife.enabled = false
	_world.weather.frozen = true
	await _frames(30)
	_player = _world.get_node("Player")
	_hud = _world.get_node("HUD")


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await _frames(3)


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(3)
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await _frames(3)


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("   PASS  ", label)
	else:
		_failed += 1
		print("   FAIL  ", label)


func _no_errors(label: String) -> void:
	var errors := _catcher.take()
	_check(errors.is_empty(), "%s without script errors" % label)
	for e in errors:
		print("         ", e)


# --- the tests ---

## Loads what was saved, as "continue" in the main menu does.
func _continue_world() -> void:
	_world.free()
	_inv.reset()
	load("res://scripts/world/world.gd").continue_saved = true
	await _open_world()


## Things on the ground that the world itself did not lay there.
func _lying(id: String) -> Array:
	return _world.get_children().filter(func(n: Node) -> bool:
		return n.is_in_group("dropped") and n.item_id == id and not n.is_queued_for_deletion())


## Dry, open ground where nothing stands.
func _free_cell() -> Vector2i:
	for x in range(1, 12):
		for z in range(1, 12):
			var cell := Vector2i(x, z)
			if _world.blocked_reason(cell) == "" and _world.terrain.height_at(x * 3.0, z * 3.0) > 0.6 \
					and _world.terrain.slope_at(x * 3.0, z * 3.0) < 0.2:
				return cell
	return Vector2i.ZERO


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, _world.terrain.height_at(x, z), z)


func _test_locked_room() -> void:
	var relay: Node3D = _world.places["relay"]
	_inv.add("fuse")
	_inv.add("green_card")
	relay.door.interact()
	relay.door.interact()
	await _frames(60)
	_player.global_position = relay.to_global(Vector3(-1.0, 0.4, 3.0))
	await _frames(10)
	_world.save_game()
	await _continue_world()
	relay = _world.places["relay"]
	_check(relay.door.is_open() and relay.door.open_left > 200.0, "the card door is still open after loading")
	# A save from before doors were saved.
	var data: Dictionary = SaveSystem.read(KEY)
	data["godot"].erase("doors")
	SaveSystem.write(data, KEY)
	await _continue_world()
	relay = _world.places["relay"]
	_check(relay.door.is_open(), "nobody is loaded behind a shut door")
	SaveSystem.erase(KEY)
	_no_errors("the card room")


func _test_phone_spear() -> void:
	await _open_world()
	_controls.touch = true
	_controls.changed.emit()
	_inv.add("spear")
	_player.choose(0)
	_player.camera_pivot.rotation.x = 0.9  # nothing but sky
	await _frames(10)
	var button = _touch_layer().buttons["interact"]
	_check(button.visible and button.caption == "ارمِ", "a phone has a button to throw the spear")
	if button.visible:
		await _tap("interact")
	_check(not _inv.has("spear"), "and it throws")
	_controls.touch = false
	_controls.changed.emit()
	_no_errors("the spear on a phone")


func _test_bed_gone() -> void:
	await _open_world()
	var start: Vector3 = _player._spawn_pos
	var bed: Node3D = _world.add_structure("bed", _ground(-9, 14), 0.0)
	bed.interact()
	bed.free()
	_player.hurt(500.0)
	await _frames(3)
	_check(_player.global_position.distance_to(start) < 1.5 and not _player.has_bed, "a bed that is gone is no home")
	_no_errors("the bed")


func _test_lying_things() -> void:
	await _open_world()
	_inv.add("spear")
	_player.choose(0)
	_player.camera_pivot.rotation.x = 0.1
	_player._throw_spear()
	await _frames(240)
	_check(_lying("spear").size() == 1, "the thrown spear lies on the ground")
	_world.save_game()
	await _continue_world()
	var spears := _lying("spear")
	_check(spears.size() == 1 and spears[0].wear == 3, "and is still there after loading, as worn as before")
	SaveSystem.erase(KEY)
	_no_errors("things on the ground")


func _test_full_bag() -> void:
	await _open_world()
	while _inv.room_for("stone_hatchet") > 0:
		_inv.add("stone_hatchet")
	var pickup: Node3D = load("res://scenes/world/pickup.tscn").instantiate()
	pickup.item_id = "water"
	pickup.position = _player.global_position
	_said.clear()
	_world.add_child(pickup)
	await _frames(60)
	_check(_said.size() == 1, "a full bag says so once, not every frame (%d)" % _said.size())
	_inv.bag().take(0, 1)
	await _frames(5)
	_check(_inv.count("water") == 1 and not is_instance_valid(pickup), "and takes it once there is room")
	_no_errors("the full bag")


func _test_drop() -> void:
	await _open_world()
	_inv.add("wood", 50)
	_inv.add("stone_hatchet")
	_inv.bag().at(_inv.bag().find("stone_hatchet"))["wear"] = 7
	_world.menu.open("bag")
	for id in ["wood", "stone_hatchet"]:
		_world.menu._picked = _inv.bag().find(id)
		_world.menu._draw()
		await _frames(2)
		_check(_world.menu._root.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "ارمِه"),
				"a chosen %s can be thrown away" % id)
		if _world.menu.has_method("drop_picked"):
			_world.menu.drop_picked()
	_world.menu.close()
	await _frames(60)
	_check(not _inv.has("wood") and not _inv.has("stone_hatchet"), "it stays on the ground under the player's feet")
	var home: Vector3 = _player.global_position
	_player.global_position = home + Vector3(8, 1, 0)
	await _frames(20)
	_player.global_position = home
	await _frames(40)
	_check(_inv.count("wood") == 50 and _inv.count("stone_hatchet") == 1, "and comes back when he returns to it")
	_check(_inv.has("stone_hatchet") and _inv.bag().at(_inv.bag().find("stone_hatchet")).get("wear", 0) == 7, "no newer than before")
	_no_errors("throwing away")


func _test_built_over() -> void:
	await _open_world()
	var cell := _free_cell()
	_check(cell != Vector2i.ZERO, "there is free ground")
	var box: Node3D = _world.add_structure("Box", _ground(cell.x * 3.0 + 1.2, cell.y * 3.0), 0.0)
	_check(_world.blocked_reason(cell) != "", "no foundation over a box")
	box.position = _ground(cell.x * 3.0 + 3.0, cell.y * 3.0)
	_check(_world.blocked_reason(cell) == "", "a box beside the cell is no hindrance")
	_no_errors("building over things")


## What the builder says to putting `what` down at `at`.
func _refusal(what: String, at: Vector3, turn := 0.0) -> String:
	var builder: Node = _player.builder
	_player.rotation.y = turn
	builder.selected = what
	builder.plan = {}
	builder.reason = ""
	builder._plan_free({"position": at, "normal": Vector3.UP})
	return builder.reason


func _test_placing_limits() -> void:
	await _open_world()
	var cell := _free_cell()
	var at := _ground(cell.x * 3.0, cell.y * 3.0)
	_player.global_position = _ground(-20, -8) + Vector3(0, 0.2, 0)
	await _frames(5)
	_check(_refusal("wooden_box", at) == "", "a box stands on open ground (%s)" % _refusal("wooden_box", at))
	var lab: Node3D = _world.places["lab"]
	_check(_refusal("furnace", lab.global_position) != "", "no furnace inside the laboratory")
	var road := Vector3.ZERO
	for i in 400:
		var flat := Vector2.from_angle(0.3) * (20.0 + i * 0.25)
		if absf(load("res://scripts/world/terrain.gd").road_offset(flat.x, flat.y)) < 0.5:
			road = _ground(flat.x, flat.y)
			break
	_check(road != Vector3.ZERO and _refusal("high_fence", road) != "", "no fence across the road")
	_world.add_structure("Box", at, 0.0)
	await _frames(3)
	_check(_refusal("furnace", at) != "", "nothing inside a box")
	_check(_refusal("wooden_box", at + Vector3(1.4, 0, 0)) == "", "but right beside it")
	var other := at + Vector3(0, 0, 9)
	_world.add_structure("high_fence", _ground(other.x, other.z), 0.0)
	await _frames(3)
	_check(_refusal("high_fence", _ground(other.x + 5.8, other.z)) == "", "fences still join end to end")
	_no_errors("placing things")


func _test_bag() -> void:
	_inv.reset()
	_inv.add("wood", 7)
	await _press("inventory")
	_check(_world.menu.mode == "bag" and _player.input_locked, "the bag opens and stops the player")
	_check(_has_text(_world.menu, "خشب") and _has_text(_world.menu, "7"), "the bag lists the wood")
	await _key(KEY_E)
	_check(_world.menu.mode == "", "the E key closes the bag")
	await _key(KEY_E)
	_check(_world.menu.mode == "bag", "the E key opens the bag")
	await _press("ui_cancel")
	_check(_world.menu.mode == "" and not paused and not _player.input_locked, "Esc closes the bag, not the game")
	await _press("craft_menu")
	_check(_world.menu.mode == "craft", "C opens crafting")
	_check(root.get_visible_rect().encloses(_world.menu._root.get_child(0).get_global_rect()), "the screen is in the middle")
	for tab in _world.menu.TABS:
		_world.menu._on_tab(tab[0])
	for id in _world.menu.RECIPES:
		_world.menu._on_recipe(id)
	await _press("craft_menu")
	_check(_world.menu.mode == "", "C closes it again")
	_no_errors("the bag and crafting")


func _has_text(node: Node, text: String) -> bool:
	if node is Label and text in node.text:
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false


func _test_crafting() -> void:
	var menu: Node = _world.menu
	_inv.reset()
	_inv.add("wood", 250)
	menu.recipe = "building_plan"
	menu.amount = 2
	_check(menu.start_job(), "a craft starts")
	_check(_inv.count("wood") == 250, "the materials stay until it is ready")
	menu.job["left"] = 0.01
	await _frames(3)
	_check(_inv.count("building_plan") == 1 and _inv.count("wood") == 230, "the first plan is ready")
	menu.job["left"] = 0.01
	await _frames(3)
	_check(_inv.count("building_plan") == 2 and menu.job.is_empty(), "the second one too, then it stops")
	menu.recipe = "metal_hatchet"
	_inv.add("wood", 300)
	_inv.add("frag", 300)
	_check(not menu.start_job(), "metal tools need a workbench")
	var bench: Node3D = _world.add_structure("workbench", _player.global_position + Vector3(2, 0, 0), 0.0)
	_check(menu.start_job(), "beside it they do not")
	menu._cancel_job()
	menu.recipe = "metal_plate"
	_inv.add("leather", 50)
	_check("غير معروفة" in menu._lacks("metal_plate") and not _inv.learn("metal_plate"), "some recipes have to be learned")
	_inv.add("scrap", 130)
	_check(_inv.learn("metal_plate") and _inv.count("scrap") == 5, "that costs scrap")
	_check("طاولة عمل 2" in menu._lacks("metal_plate"), "and the better bench")
	bench.free()
	_no_errors("crafting")


## Stands in front of something and looks at it.
func _look_at(from: Vector3, at: Vector3) -> void:
	_player.global_position = from
	_player.velocity = Vector3.ZERO
	await _frames(8)
	var eyes: Vector3 = _player.camera_pivot.global_position
	var way := at - eyes
	_player.rotation.y = atan2(-way.x, -way.z)
	_player.camera_pivot.rotation.x = atan2(way.y, Vector2(way.x, way.z).length())
	await _frames(4)


## Holds the right mouse button, moves the mouse and lets go.
func _wheel(piece: String) -> void:
	var bar: Array = _player.builder.BAR
	var by := Vector2.from_angle(TAU * bar.find(piece) / bar.size() - PI * 0.5) * 110.0
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(2)
	_check(_player.builder.wheel.visible, "the wheel is open")
	_player.builder.wheel.push(by)
	event = InputEventAction.new()
	event.action = "interact"
	Input.parse_input_event(event)
	await _frames(2)


## Builds a real house with the plan, by looking and clicking.
func _test_house() -> void:
	var b: Node = _player.builder
	# The sack from the death before lies where the house goes, and nothing is
	# built over things.
	for node in _world.structures():
		if node.get_meta("structure") == "sack":
			_check(_world.blocked_reason(Vector2i(roundi(node.position.x / 3.0), roundi(node.position.z / 3.0))) != "", "no house over the sack")
			node.free()
	_world.sack = null
	_inv.reset()
	await _press("build_open")
	_check(not b.active, "Q needs a building plan")
	_inv.add("building_plan")
	_inv.add("hammer")
	_inv.add("wood", 1000)
	_player.choose(-1)
	await _press("build_open")
	_check(b.active and _player.hand() == "building_plan", "Q takes the plan into the hand")
	await _press("build_open")
	_check(not b.active and _player.hand() == "", "Q again puts it away")
	await _press("build_open")
	await _wheel("wall")
	_check(b.selected == "wall", "the wheel selects the wall (%s)" % b.selected)
	var ground: float = _world.terrain.height_at(0, 0)
	await _look_at(Vector3(0, ground + 0.1, 4.5), Vector3(0, ground, 0))
	_check(not b.place(), "no wall without a foundation")
	await _wheel("foundation")
	_check(b.place(), "a foundation (%s)" % b.reason)
	_check(_inv.count("wood") == 990, "it costs 10 wood")
	var base: float = _world.rules.slots["f/0/0"]["base"]
	await _look_at(Vector3(3, ground + 0.1, 4.5), Vector3(3, ground, 0))
	_check(b.place() and is_equal_approx(_world.rules.slots["f/1/0"]["base"], base), "a second one at the same height")
	# Walls around, from the outside.
	var walls := [["wall", Vector3(0, 0, -5), Vector3(0, 1.4, -1.5)], ["window", Vector3(3, 0, -5), Vector3(3, 1.4, -1.5)],
			["wall", Vector3(-5, 0, 0), Vector3(-1.5, 1.4, 0)], ["wall", Vector3(8, 0, 0), Vector3(4.5, 1.4, 0)],
			["wall", Vector3(3, 0, 5), Vector3(3, 1.4, 1.5)], ["door", Vector3(0, 0, 5), Vector3(0, 1.4, 1.5)]]
	for w in walls:
		b.select(w[0])
		await _look_at(w[1] + Vector3(0, base + 0.1, 0), w[2] + Vector3(0, base, 0))
		_check(b.place(), "%s at %s (%s)" % [w[0], w[2], b.reason])
	_check(_world.rules.slots.has("w/0/0/0/0") and _world.rules.slots["w/0/0/0/0"]["piece"] == "door", "the doorway is where it was aimed")
	b.stop()

	# In through the doorway: the foundation is a step, not a wall.
	await _look_at(Vector3(0, base, 4.2), Vector3(0, base + 1.6, 0))
	Input.action_press("move_forward")
	await _frames(45)
	Input.action_release("move_forward")
	_check(_player.global_position.z < 1.0 and _player.global_position.y > base - 0.1, "the player walks in %s" % _player.global_position)
	Input.action_press("move_forward")
	await _frames(60)
	Input.action_release("move_forward")
	_check(_player.global_position.z > -1.5, "the back wall is solid")

	# The door: hang it, close it, it blocks; open it, it does not.
	_inv.add("wooden_door")
	await _look_at(Vector3(0.45, base, 4.0), Vector3(0.45, base + 1.2, 1.5))
	var doorway: Node
	for piece in _world.pieces():
		if piece.piece_id() == "door":
			doorway = piece
	doorway.interact()
	_check(doorway.has_door and not _inv.has("wooden_door"), "the crafted door hangs in the doorway")
	await _look_at(Vector3(0, base, 4.0), Vector3(0, base + 1.2, 1.5))
	_check(b.target() == doorway and "فتح" in doorway.prompt(), "the crosshair finds the door")
	Input.action_press("move_forward")
	await _frames(50)
	Input.action_release("move_forward")
	_check(_player.global_position.z > 1.6, "the closed door blocks")
	await _press("interact")
	_check(doorway.is_open, "the interact button opens the door")

	# Roof, upgrade, demolish.
	b.start("roof")
	b._turn = 0
	await _look_at(Vector3(0, base + 0.2, 5.5), Vector3(0, base + 4.0, 0))
	_check(b.place(), "a roof on the walls (%s)" % b.reason)
	b.stop()
	_check(_refusal("wooden_box", Vector3(0, base, 0)) == "", "a box can stand inside the house (%s)" % b.reason)
	b.stop()
	_inv.add("wood", 600)
	await _look_at(Vector3(-5, base, 0), Vector3(-1.5, base + 1.4, 0))
	var wall: Node = b.target()
	await _press("upgrade_build")
	_check(wall != null and wall.tier == "Wood" and wall.health == 250.0, "H upgrades the wall")
	_check(_hud.upgrade_panel.get_child_count() > 0, "the upgrade panel is shown")
	wall.health = 100.0
	var before: int = _inv.count("wood")
	await _press("upgrade_build")
	_check(wall.health == 250.0 and _inv.count("wood") == before - 20, "H repairs a damaged wall for a tenth")
	var count: int = _world.pieces().size()
	await _press("demolish")
	_check(_world.pieces().size() == count, "one X only asks")
	await _press("demolish")
	await _frames(2)
	_check(_world.pieces().size() == count - 1, "the second X takes the wall down")
	_no_errors("the house")


func _test_storage() -> void:
	var base: float = _world.rules.slots["f/1/0"]["base"]
	var cupboard: Node = _world.add_piece(BuildRules_.entry("cupboard", Vector2i(1, 0), 0, 0, base))
	_inv.reset()
	_inv.add("wood", 400)
	_inv.add("water", 3)
	_player.global_position = Vector3(3, base + 0.1, 0.8)
	cupboard.interact()
	_check(_world.menu.mode == "storage", "E opens the cupboard")
	_world.menu.slot_clicked(_inv.bag(), _inv.bag().find("wood"))
	_check(cupboard.storage.count("wood") == 400 and _inv.count("wood") == 0, "a click stores the wood")
	_world.menu.slot_clicked(cupboard.storage, cupboard.storage.find("wood"))
	_check(_inv.count("wood") == 400, "a click takes it back")
	_world.menu.slot_clicked(_inv.bag(), _inv.bag().find("wood"))
	_world.menu.close()

	# Upkeep: paid from the cupboard; without it the house decays.
	for piece in _world.pieces():
		piece.set_tier("Wood")
	var pieces: int = _world.pieces().size()
	_world._daily_upkeep()
	_check(cupboard.storage.count("wood") == 400 - 4 * pieces, "the cupboard pays the daily upkeep")
	var healthy: bool = _world.pieces().all(func(p: Node) -> bool: return p.health == p.max_health)
	_check(healthy, "a paid house stays healthy")
	cupboard.storage.items.clear()
	_world._daily_upkeep()
	_check(cupboard.health == 200.0, "an empty cupboard lets the house decay (%.0f)" % cupboard.health)
	for piece in _world.pieces():
		piece.set_tier("Wood")
	cupboard.storage.add("stone", 55)

	# Placing a crafted box from the bag.
	_inv.add("wooden_box")
	_world.menu.open("bag")
	_world.menu.slot_clicked(_inv.bag(), _inv.bag().find("wooden_box"))
	_world.menu.use_picked()
	await _look_at(Vector3(-8, _world.terrain.height_at(-8, 6) + 0.1, 6), Vector3(-8, _world.terrain.height_at(-8, 3), 3))
	_check(_player.builder.place() and not _inv.has("wooden_box"), "the box is placed (%s)" % _player.builder.reason)
	for node in _world.structures():
		if node.get_meta("structure") == "Box":
			node.storage.add("cloth", 9)
	_no_errors("storage and upkeep")


## The screens are laid out by hand, so an Arabic system must not mirror them.
func _test_arabic_screen() -> void:
	var screen := root.get_visible_rect()
	_check(TranslationServer.get_locale() == "ar" and screen.encloses(_hud.health_bar.get_global_rect()),
			"the vitals are on the screen in Arabic %s" % _hud.health_bar.get_global_rect())
	_world.menu.open("craft")
	var outside := 0
	for node: Control in _world.menu._root.find_children("*", "Button", true, false):
		var r := node.get_global_rect()
		outside += int(r.position.x < 0.0 or r.end.x > screen.end.x)  # downwards the list scrolls
	_check(outside == 0, "the crafting buttons are on the screen in Arabic (%d outside)" % outside)
	_world.menu.close()


func _test_new_pieces() -> void:
	var at := Vector2i(-3, -3)
	var base: float = _world.terrain.height_at(-9, -9) + 1.5
	var made := []
	for p in [["foundation", at, 0, 0], ["garage", at, 0, 2], ["half", at, 0, 1], ["bars", at, 0, 0], ["wall", at, 0, 3],
			["corner", at + Vector2i(0, 1), 0, 2], ["slant", at + Vector2i(0, 1), 0, 2], ["corner_floor", at + Vector2i(0, 1), 1, 2], ["roof", at, 1, 0]]:
		var e: Dictionary = BuildRules_.entry(p[0], p[1], p[2], p[3], base)
		_check(_world.rules.is_allowed(e), "%s is allowed" % p[0])
		made.append(_world.add_piece(e))
	await _frames(3)
	var garage: Node = made[1]
	garage.interact()
	_check(not garage.has_door, "a garage needs its door")
	_inv.reset()
	_inv.add("garage_door")
	garage.interact()
	_check(garage.has_door and not garage.is_open, "the door hangs")
	garage.interact()
	await _frames(60)
	_check(garage.is_open and garage._hinge.position.y > 2.0, "and rolls up")
	# The hammer: turning the roof, and taking back a fresh mistake.
	_inv.add("hammer")
	_player.builder._target = made[8]
	_check(_player.builder.turn_target() and made[8].entry["side"] == 1, "the hammer turns a roof")
	for fresh in [true, false]:
		var piece: Node = made[3] if fresh else made[6]
		if not fresh:
			piece.age = 9999.0
		_inv.reset()
		_inv.add("hammer")
		_player.builder._target = piece
		_player.builder._demolish_wait = 1.0
		_player.builder.demolish()
		_check(_inv.count("wood") == (15 if fresh else 7), "%s wood comes back (%d)" % ["all" if fresh else "half of the", _inv.count("wood")])
	for piece in _world.pieces():
		if piece.entry["cell"] in [at, at + Vector2i(0, 1)] and not piece.is_queued_for_deletion():
			_world.remove_piece(piece)
	await _frames(3)
	_no_errors("the new pieces")


func _test_nothing_lost() -> void:
	# Hitting a tree with a nearly full stack.
	var tree: Node
	for node in _world._live_nodes.values():
		if node.kind == 0 and node.hits_left == 5:
			tree = node
			break
	_inv.reset()
	_inv.add("wood", 29970)
	_player._gather_from(tree)
	_check(_inv.count("wood") == 30000 and tree.hits_left == 4, "the stack is filled up (%d)" % _inv.count("wood"))
	_player._gather_from(tree)
	_check(tree.hits_left == 4, "a full bag does not use up the tree")

	# A cupboard that falls down, and a box that stood on the same foundation.
	var at := Vector2i(3, -2)
	var base: float = _world.terrain.height_at(9, -6) + 2.0
	_inv.reset()
	_inv.add("wood", 29800)
	var ground: Node = _world.add_piece(BuildRules_.entry("foundation", at, 0, 0, base))
	var cupboard: Node = _world.add_piece(BuildRules_.entry("cupboard", at, 0, 0, base))
	cupboard.storage.add("wood", 500)
	var box: Node3D = _world.add_structure("Box", Vector3(10, base, -5), 0.0)
	await _frames(3)
	var before: Array = _world.structures()
	_world.remove_piece(ground)
	await _frames(3)
	var wood: int = _inv.count("wood")
	var spare: Node
	for node in _world.structures():
		if not node in before:
			spare = node
			wood += node.storage.count("wood")
	_check(_inv.count("wood") == 30000 and wood == 30300, "what does not fit into the bag lies in a box (%d)" % wood)
	_check(absf(box.position.y - _world.terrain.height_at(10, -5)) < 0.3, "a box falls with its floor (%.1f)" % box.position.y)
	box.free()
	if spare:
		spare.free()

	# The hammer does not destroy what the bag can not take.
	_inv.reset()
	_inv.add("hammer")
	for id in load("res://scripts/core/items.gd").registry():
		if _inv.used_slots() < _inv.capacity and id != "bed":
			_inv.add(id)
	var fire: Node3D = _world.add_structure("bed", _player.global_position + Vector3(0, 0, -30), 0.0)
	_player.builder._target = fire
	_player.builder._demolish_wait = 1.0
	_check(not _player.builder.demolish() and not fire.is_queued_for_deletion(), "a full bag keeps the bed standing")
	fire.free()
	_inv.reset()
	_no_errors("keeping every item")


func _test_messages() -> void:
	_player.thirst = 60.01
	_said.clear()
	_player._tick_survival(1.0)
	_check("T" in " ".join(_said), "the thirst message names the real key: %s" % " ".join(_said))
	_controls.touch = true
	_player.thirst = 60.01
	_said.clear()
	_player._tick_survival(1.0)
	_check("الشريط" in " ".join(_said), "and the belt on a phone")
	var texts: Script = load("res://scripts/ui/texts.gd")  # needs the autoloads, like world.gd
	_check("«بناء»" in texts.about("building_plan") and not "{" in texts.about("hammer"), "the item texts do the same")
	_controls.touch = false
	_player.thirst = 100.0

	_player.temperature = 25.01
	_player._is_night = true
	_said.clear()
	for i in 3:
		_player._tick_survival(0.1)
	_check(_said.size() == 1 and "البرد" in _said[0], "freezing warns once: %s" % " ".join(_said))
	_player.temperature = 100.0

	_said.clear()
	_player.health = 100.0
	_player._was_on_floor = false
	_player._fall_speed = -40.0
	_player._apply_fall_damage()
	_check(not _said.is_empty() and "متّ" in _said[-1], "a deadly fall ends with the death message")
	_no_errors("the messages")


func _test_bag_size() -> void:
	const Crafting := preload("res://scripts/core/crafting.gd")
	_inv.reset()
	_check(_inv.add("wood", 200) and _inv.add("stone", 100), "the bag holds the hatchet materials")
	_check(_inv.craft("stone_axe")["ok"], "a stone hatchet can be crafted")
	_check(_inv.count("stone_hatchet") == 1, "the hatchet is in the bag")
	# Every recipe has to be possible with the plain bag.
	var impossible: PackedStringArray = []
	for id in Crafting.all_recipes():
		_inv.reset()
		var needed := Crafting.ingredients_of(Crafting.get_recipe(id))
		for item in needed:
			_inv.add(item, needed[item])
		if not _inv.craft(id)["ok"]:
			impossible.append(id)
	_check(impossible.is_empty(), "every recipe can be crafted (impossible: %s)" % ", ".join(impossible))
	_inv.reset()
	_catcher.take()


func _test_food_and_water() -> void:
	_inv.reset()
	_inv.add("water", 1)
	_player.thirst = 20.0
	_player._drink_water()
	_check(_player.thirst >= 59.0, "water quenches the thirst (%.0f)" % _player.thirst)
	_check(_inv.count("water") == 0, "the bottle is used up")
	_player.thirst = 100.0
	_inv.add("water", 1)
	_player._drink_water()
	_check(_inv.count("water") == 1, "no water is wasted when not thirsty")
	_inv.add("bandage", 1)
	_player.health = 50.0
	_player.bleeding = 1.0
	_player._use_heal()
	_check(_player.bleeding == 0.0, "a bandage stops the bleeding")
	_no_errors("eating and drinking")


func _test_death() -> void:
	_player.thirst = 0.0
	_player.temperature = 5.0
	_player.radiation = 40.0
	_player.bleeding = 1.0
	_player.health = 0.01
	await _frames(20)
	_check(_player.health > 90.0, "dying of thirst respawns the player (hp %.0f)" % _player.health)
	_check(_player.thirst > 50.0, "the respawn refills the thirst (%.0f)" % _player.thirst)
	_check(_player.temperature > 50.0 and _player.radiation < 1.0 and _player.bleeding == 0.0,
			"the respawn clears cold, radiation and bleeding")
	_no_errors("dying")


func _test_world_edge() -> void:
	_player.global_position = Vector3(500, 0, 500)  # far out at sea
	await _frames(300)
	var at: Vector3 = _player.global_position
	_check(Vector2(at.x, at.z).length() < 170.0 and at.y > -2.0, "the sea keeps the player on the map, swimming %s" % at)
	_no_errors("swimming")
	_player.global_position = _player._spawn_pos
	await _frames(20)
	_check(_player.is_on_floor(), "the player stands on the ground at the camp")


## Looks straight at a tree and hits it, like a player would.
func _test_gather_by_hand() -> void:
	_inv.reset()
	var tree: Node3D
	for child in _world.get_children():
		if child.has_method("gather") and child.kind == 0:
			tree = child
			break
	for view in [true, false]:
		_player.first_person = view
		_player.global_position = tree.global_position + Vector3(0.0 if view else -0.65, 0.3, 2.4)
		_player.rotation.y = 0.0
		_player.camera_pivot.rotation.x = 0.0
		await _frames(30)
		var before: int = _inv.count("wood")
		await _press("interact")
		_check(_inv.count("wood") > before, "hitting a tree gives wood (%s person)" % ("first" if view else "third"))
	await _press("toggle_camera")
	_check(_player.first_person, "V changes the camera")
	_player.global_position = _player._spawn_pos
	_no_errors("gathering")


func _test_belt() -> void:
	_inv.reset()
	_player.choose(-1)
	_inv.add("stone_hatchet")
	_inv.add("canned_food", 2)
	_inv.add("bandage", 2)
	await _key(KEY_1)
	_check(_player.hand() == "stone_hatchet" and _player._held == "stone_hatchet", "1 takes the hatchet into the hand")
	_check(_hud._in_hand.text == "فأس حجري", "its name stands above the belt")
	var tree: Node
	for node in _world._live_nodes.values():
		if node.kind == 0 and node.hits_left == 5:
			tree = node
			break
	_player._gather_from(tree)
	_check(_inv.count("wood") == 100, "the hatchet in the hand doubles the wood")
	await _key(KEY_1)
	_check(_player.hand() == "", "1 again puts it away")
	_said.clear()
	_player._told_about_tools = false
	_player._gather_from(tree)
	_check(_inv.count("wood") == 150 and "أمسك" in _said[-1], "in the bag it does not, and the game says so")
	_player._hit_wait = 0.0
	_player.hunger = 40.0
	await _key(KEY_2)
	await _press("attack")
	_check(_player.hunger > 60.0 and _inv.count("canned_food") == 1, "the hit button eats what is in the hand")
	await _frames(40)
	_player.hunger = 100.0
	_player.thirst = 100.0
	await _press("attack")
	_check(_inv.count("canned_food") == 1, "nothing is wasted when full")
	for i in 2:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_WHEEL_DOWN
		event.pressed = i == 0
		Input.parse_input_event(event)
	await _frames(3)
	_check(_player.belt_slot == 2 and _player.hand() == "bandage", "the mouse wheel goes to the next slot")
	# A campfire in the hand can be placed, and then the hand is empty.
	_inv.add("campfire")
	_player.equip(_inv.bag().find("campfire"))
	_check(_player.builder.active and _player.builder._from_bag, "a campfire in the hand can be placed")
	await _look_at(Vector3(-14, _world.terrain.height_at(-14, 6) + 0.1, 6), Vector3(-14, _world.terrain.height_at(-14, 3), 3))
	var fires: int = get_nodes_in_group("bonfire").size()
	_check(_player.builder.place() and get_nodes_in_group("bonfire").size() == fires + 1, "it stands (%s)" % _player.builder.reason)
	_check(not _player.builder.active and _player.hand() == "", "afterwards the hand is empty")
	for node in get_nodes_in_group("bonfire"):
		node.free()
	_no_errors("the belt")


func _test_work() -> void:
	# The mark on a tree: a hit on it counts twice, a tool wears out.
	_inv.reset()
	_inv.add("stone_hatchet")
	_player.choose(0)
	var tree: Node3D
	for node in _world._live_nodes.values():
		if node.kind == 0 and node.hits_left == 5:
			tree = node
			break
	var at := tree.global_position + Vector3(0, 1.3, 0.4 * tree.scale.z)
	_player._gather_from(tree, at)
	_check(tree._mark != null and tree._mark.visible and tree.hits_left == 4, "the first hit leaves a mark")
	_player._gather_from(tree, tree._mark.global_position)
	_check(tree.hits_left == 2 and _inv.count("wood") == 300, "a hit on the mark counts twice (%d)" % _inv.count("wood"))
	_check(_inv.bag().at(0)["wear"] == 2, "the hatchet wears out")
	_inv.bag().at(0)["wear"] = 149
	_player._gather_from(tree)
	_check(not _inv.has("stone_hatchet"), "and breaks in the end")
	_inv.add("stone_hatchet")
	_inv.bag().at(_inv.bag().find("stone_hatchet"))["wear"] = 75
	_inv.add("wood", 100)
	_inv.add("stone", 100)
	var wood: int = _inv.count("wood")
	_check(_inv.repair(_inv.bag().find("stone_hatchet")) and _inv.count("wood") == wood - 30, "a repair costs a part of the recipe")

	# The furnace works on its own.
	var furnace: Node3D = _world.add_structure("furnace", _player.global_position + Vector3(2, 0, 2), 0.0)
	_check(not furnace.toggle(), "a furnace without wood stays cold")
	furnace.storage.add("wood", 20)
	furnace.storage.add("iron", 12)
	furnace.interact()
	_check(_world.menu.mode == "storage", "the furnace opens like a box")
	_world.menu._on_toggle()
	furnace._process(10.0)
	_check(furnace.storage.count("frag") == 12 and furnace.storage.count("iron") == 0, "iron becomes metal (%d)" % furnace.storage.count("frag"))
	_check(furnace.storage.count("wood") < 20, "and that burns wood")
	_world.menu.close()
	var data: Dictionary = furnace.save_data()
	_check(data["lit"] and data["items"].size() == 2, "a burning furnace is saved")
	furnace.free()
	var fire: Node3D = _world.add_structure("Bonfire", _player.global_position + Vector3(1.5, 0, 0), 0.0)
	fire.storage.add("raw_meat", 2)
	fire._process(17.0)
	_check(fire.storage.count("cooked_meat") == 2, "the campfire cooks")
	_check(_player._is_near_fire(), "it warms")
	fire.load_data({"lit": false})
	_check(not _player._is_near_fire(), "a cold one does not")
	fire.free()
	_no_errors("furnace, fire and tools")


func _creature(type: int, away: float) -> Node:
	var c: Node = _world.wildlife.spawn(type, _player.global_position + Vector3(0, 0.3, -away))
	await _frames(2)
	return c


func _reset_player() -> void:
	_player.global_position = _player._spawn_pos
	_player.velocity = Vector3.ZERO
	_player.rotation.y = 0.0
	_player.camera_pivot.rotation.x = -0.15
	_player.health = 100.0
	_player.hunger = 90.0
	_player.thirst = 90.0
	_player.temperature = 100.0
	_player.bleeding = 0.0
	await _frames(5)


func _test_animals() -> void:
	var A: Script = load("res://scripts/core/animals.gd")
	_inv.reset()
	await _reset_player()
	var deer: Node = await _creature(A.Type.DEER, 8.0)
	await _frames(60)
	_check(deer.mood == deer.Mood.FLEE and deer.global_position.distance_to(_player.global_position) > 10.0, "a deer runs away")
	deer.free()

	_said.clear()
	var wolf: Node = await _creature(A.Type.WOLF, 9.0)
	await _frames(20)
	_check(wolf.mood == wolf.Mood.WARN and "يعوي" in " ".join(_said), "a wolf howls first")
	await _frames(110)
	_check(wolf.mood == wolf.Mood.CIRCLE and _player.health >= 99.0, "then it circles")
	await _frames(420)
	_check(_player.health < 95.0, "and then it bites (%.0f)" % _player.health)
	_inv.add("torch")
	_player.choose(0)
	await _frames(20)
	_check(wolf.mood == wolf.Mood.CIRCLE, "a torch keeps it away")
	_player.choose(-1)
	_player.health = 100.0
	_player.bleeding = 0.0
	wolf.life.health = 20.0
	_check(wolf.hurt(20.0) and wolf.is_dead(), "it can be killed")
	var got := 0
	for i in 3:
		_player._gather_from(wolf)
	got = _inv.count("raw_meat")
	_check(got == 2 and _inv.count("leather") == 5 and _inv.count("bandage") == 1, "its body gives meat and leather")
	await _frames(3)
	_check(not is_instance_valid(wolf), "and is gone afterwards")

	# Behind a wall nobody is bitten, and the guard does not see through it.
	await _reset_player()
	var guard: Node = await _creature(A.Type.SCIENTIST, 12.0)
	_check(guard._sees_player(), "a guard sees the player")
	var fence: Node3D = _world.add_structure("high_fence", _player.global_position + Vector3(0, 0, -5), 0.0)
	await _frames(3)
	_check(not guard._sees_player(), "but not through a fence")
	fence.free()
	# Shots miss by chance: wait for a hit, not for a fixed few seconds.
	for i in 1200:
		if _player.health < 100.0:
			break
		await physics_frame
	_check(_player.health < 100.0, "he shoots (%.0f)" % _player.health)
	guard.free()
	_world.wildlife.enabled = true
	await _frames(40)
	var alive := get_nodes_in_group("creature").size()
	_check(alive > 10, "the island fills with animals (%d)" % alive)
	var near := get_nodes_in_group("creature").filter(func(c: Node) -> bool: return c.global_position.distance_to(_player.global_position) < 35.0)
	_check(near.is_empty(), "none of them beside the player")
	_world.wildlife.enabled = false
	_world.wildlife.clear()
	await _frames(3)
	_no_errors("the animals")


func _test_weapons() -> void:
	var A: Script = load("res://scripts/core/animals.gd")
	_inv.reset()
	await _reset_player()
	_inv.add("spear")
	_player.choose(0)
	var boar: Node = await _creature(A.Type.BOAR, 3.2)
	boar.set_physics_process(false)
	_player._hit_wait = 0.0
	_player._hit()
	_check(boar.life.health == 40.0, "a spear stabs (%.0f)" % boar.life.health)
	_player._hit_wait = 0.0
	_player._throw_spear()
	_check(not _inv.has("spear"), "a thrown spear leaves the hand")
	await _frames(40)
	_check(not is_instance_valid(boar) or boar.is_dead(), "and hits hard")
	_player.global_position += Vector3(0, 0, -3.0)
	await _frames(20)
	_check(_inv.has("spear") and _inv.bag().at(_inv.bag().find("spear"))["wear"] == 4, "it can be picked up again")
	if is_instance_valid(boar):
		boar.free()

	await _reset_player()
	_inv.reset()
	_inv.add("bow")
	_inv.add("arrow", 3)
	_player.choose(_inv.bag().find("bow"))
	var deer: Node = await _creature(A.Type.DEER, 9.0)
	deer.set_physics_process(false)
	_player.camera_pivot.rotation.x = -0.08
	_send_attack(true)
	await _frames(60)
	_check(_player._pull > 0.8, "holding the button draws the bow")
	_send_attack(false)
	await _frames(40)
	_check(_inv.count("arrow") == 2 and deer.life.health < 30.0, "the arrow hits (%.0f)" % deer.life.health)
	_inv.reset()
	_inv.add("pistol")
	_inv.add("ammo", 2)
	_player.choose(0)
	await _press("attack")
	_check(deer.is_dead() and _inv.count("ammo") == 1, "the pistol too")
	deer.free()
	_no_errors("the weapons")


func _send_attack(down: bool) -> void:
	var event := InputEventAction.new()
	event.action = "attack"
	event.pressed = down
	Input.parse_input_event(event)


func _test_sack() -> void:
	_inv.reset()
	await _reset_player()
	_inv.add("wood", 1200)
	_inv.add("stone_hatchet")
	_player.global_position = Vector3(9, _world.terrain.height_at(9, 9) + 0.1, 9)
	await _frames(3)
	_player.hurt(500.0)
	_check(_inv.total_count() == 0 and is_instance_valid(_world.sack), "dying leaves everything in a sack")
	_check(_player.global_position.distance_to(_player._spawn_pos) < 1.0 and _player.health == 100.0, "and the player starts again")
	await _frames(3)
	_check("حقيبتك" in _hud._sack_tag.text and _hud._sack_tag.visible, "the screen shows the way back")
	_player.global_position = _world.sack.global_position + Vector3(1, 0.2, 0)
	_world.sack.interact()
	for slot in [0, 1, 2]:
		for item in _world.sack.storage.to_array():
			_world.menu.slot_quick(_world.sack.storage, item["slot"])
	_check(_inv.count("wood") == 1200 and _inv.has("stone_hatchet"), "everything can be taken back")
	await _frames(5)
	_check(not is_instance_valid(_world.sack) and _world.menu.mode == "", "the empty sack is gone")
	var bed: Node3D = _world.add_structure("bed", Vector3(-9, _world.terrain.height_at(-9, 4), 4), 0.0)
	var old: Vector3 = _player._spawn_pos
	bed.interact()
	_player.hurt(500.0)
	_check(_player.global_position.distance_to(bed.global_position) < 1.5, "a bed is the new start")
	_player._spawn_pos = old
	_world.sack.free()
	bed.free()
	await _reset_player()
	_no_errors("dying and beds")


func _test_clothes() -> void:
	_inv.reset()
	await _reset_player()
	for id in ["hide_vest", "hide_pants", "wolf_hood", "cloth_shirt"]:
		_inv.add(id)
	_world.menu.open("bag")
	await _frames(2)
	_world.menu.slot_clicked(_inv.bag(), _inv.bag().find("cloth_shirt"))
	_world.menu.use_picked()
	_check("cloth_shirt" in _inv.wear.ids() and "cloth_shirt" in _player.visual.worn, "a shirt is put on and seen")
	await _frames(2)
	await _drag(_view(_inv.bag(), _inv.bag().find("hide_vest")), _view(_inv.wear, 2))
	_check("hide_vest" in _inv.wear.ids() and _inv.has("cloth_shirt"), "a vest is dragged over it, the shirt comes back")
	await _drag(_view(_inv.bag(), _inv.bag().find("hide_pants")), _view(_inv.wear, 0))
	_check(not "hide_pants" in _inv.wear.ids(), "trousers do not go on the head")
	_world.menu.slot_quick(_inv.bag(), _inv.bag().find("hide_pants"))
	_world.menu.slot_quick(_inv.bag(), _inv.bag().find("wolf_hood"))
	_check(_inv.wear.ids().size() == 3, "a quick move dresses too")
	_world.menu.close()
	var safe: Dictionary = _inv.protection()
	_player.hurt(50.0)
	_check(absf(_player.health - (100.0 - 50.0 * (1.0 - safe["hit"]))) < 1.0, "the clothes take a part of the hit (%.0f)" % _player.health)
	_player._is_night = true
	_player.temperature = 80.0
	_player._tick_survival(10.0)
	_check(_player.temperature > 73.0, "and keep the cold out (%.1f)" % _player.temperature)
	_player.set_look({"woman": true, "skin": 3, "hair": 1})
	_check(_player.visual.look["skin"] == 3 and _player.visual.look["woman"], "the look can be chosen")
	_player.hurt(900.0)
	_check(_inv.wear.ids().is_empty() and _world.sack.storage.count("hide_vest") == 1, "clothes lie in the sack as well")
	_world.sack.free()
	await _reset_player()
	await _press("crouch")
	await _frames(40)
	_check(_player.crouching and _player.camera_pivot.position.y < 1.1, "crouching lowers the eyes")
	await _press("crouch")
	_no_errors("clothes and look")


func _test_places() -> void:
	_inv.reset()
	await _reset_player()
	for id in ["relay", "lab"]:
		var place: Node3D = _world.places[id]
		# The player walks in through the entrance, up to the card door.
		_player.global_position = place.to_global(Vector3(-1.7, 0.6, -9.5 if id == "lab" else -7.5))
		_player.rotation.y = place.rotation.y + PI
		_player.camera_pivot.rotation.x = 0.0
		await _frames(20)
		Input.action_press("move_forward")
		await _frames(150 if id == "lab" else 105)
		Input.action_release("move_forward")
		var inside: Vector3 = place.to_local(_player.global_position)
		_check(inside.z > -3.5 and inside.z < 1.0 and absf(inside.y) < 1.0, "the %s can be entered %s" % [id, inside])
		var door: Node3D = place.door
		door.interact()
		_check(not door.powered, "no fuse, no light")
		_inv.add("fuse")
		_inv.add(door.card)
		door.interact()
		_check(door.powered and not door.is_open() and not _inv.has("fuse"), "the fuse brings the light back")
		door.interact()
		_check(door.is_open() and not _inv.has(door.card), "the card opens the door")
		await _frames(60)
		_player.global_position = place.to_global(Vector3(1.3, 0.3, 0.0))
		await _frames(5)
		Input.action_press("move_forward")
		await _frames(50)
		Input.action_release("move_forward")
		inside = place.to_local(_player.global_position)
		_check(inside.z > 1.6, "and the way is free (%.1f)" % inside.z)
		if id == "lab":
			_player.radiation = 0.0
			await _frames(120)
			_check(_player.radiation > 2.0, "the laboratory is poisoned (%.1f)" % _player.radiation)
			var bare: float = _player.radiation
			_inv.add("hazmat")
			_inv.put_on(_inv.bag().find("hazmat"))
			_player.radiation = 0.0
			await _frames(120)
			_check(_player.radiation < bare * 0.3, "the suit helps (%.1f)" % _player.radiation)
	var crate: Node = _world.places["relay"].boxes[0]
	_check(crate.storage.count("blue_card") == 1, "the relay holds the blue card")
	crate.storage.items.clear()
	await _frames(3)
	_check(not crate.visible and crate.left > 800.0, "an empty crate goes away")
	crate.left = 0.01
	await _frames(3)
	_check(crate.visible and crate.storage.count("blue_card") == 1, "and comes back full")
	_check(not _player.builder.demolish(), "nobody takes the places down")
	var far := Vector2i(6, 32)
	_check(not _world.blocked_reason(far).is_empty(), "nobody builds there")
	_world.wildlife.enabled = true
	await _reset_player()
	await _frames(40)
	var guards := get_nodes_in_group("creature").filter(func(c: Node) -> bool: return c.is_guard())
	_check(guards.size() == 4, "four guards watch the places (%d)" % guards.size())
	_world.wildlife.enabled = false
	_world.wildlife.clear()
	for guard in guards:
		guard.free()
	await _frames(3)
	_no_errors("the places")


func _test_weather() -> void:
	await _reset_player()
	var sky: Node = _world.weather
	_world._time_of_day = 0.2
	await _frames(3)
	var bright: float = _world.sun.light_energy
	sky.state.load_data({"id": "storm", "left": 300})
	sky.wet = 1.0
	sky.light = 0.45
	_player.temperature = 90.0
	await _frames(120)
	_check(_player.temperature < 88.0, "rain is cold (%.1f)" % _player.temperature)
	_check(_world.sun.light_energy < bright * 0.7, "and dark")
	var roof: Array = []
	for e in [BuildRules_.entry("foundation", Vector2i(0, 0), 0, 0, 2.9), BuildRules_.entry("wall", Vector2i(0, 0), 0, 0, 2.9), BuildRules_.entry("floor", Vector2i(0, 0), 1, 0, 2.9)]:
		roof.append(_world.add_piece(e))
	_player.global_position = Vector3(0, 3.1, 0)
	await _frames(40)
	_check(sky.is_sheltered(), "a roof keeps it off")
	_player.temperature = 80.0
	await _frames(60)
	_check(_player.temperature > 80.5, "under it the player warms up")
	for piece in roof:
		if is_instance_valid(piece) and not piece.is_queued_for_deletion():
			_world.remove_piece(piece)
	sky.state.load_data({"id": "clear", "left": 300})
	sky.wet = 0.0
	sky.light = 1.0
	await _reset_player()
	_no_errors("the weather")


func _test_goals() -> void:
	_inv.reset()
	var q: Node = _world.quests
	q.step = 0
	await _frames(40)
	_check(q.step == 0 and "خشب" in _hud._goal_text.text, "the first goal is on the screen")
	_inv.add("wood", 120)
	_inv.add("stone", 120)
	_inv.add("stone_hatchet")
	_player.choose(0)
	await _frames(130)
	_check(q.step == 3, "reached goals move on (%d)" % q.step)
	q.step = 12
	await _frames(40)
	_check(_hud._goal_tag.visible and "م" in _hud._goal_tag.text, "the petrol station is shown on the screen")
	_no_errors("the goals")


## Real mouse events: take a stack, move it, let go over another slot.
func _drag(from: Vector2, to: Vector2) -> void:
	for step in 4:
		var event: InputEventMouse = InputEventMouseMotion.new() if step in [1, 2] else InputEventMouseButton.new()
		event.position = root.get_final_transform() * (from if step == 0 else (from.lerp(to, 0.5) if step == 1 else to))
		event.global_position = event.position
		if event is InputEventMouseButton:
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = step == 0
		if step < 3:
			event.button_mask = MOUSE_BUTTON_MASK_LEFT
		if event is InputEventMouseMotion:
			event.relative = (to - from) * 0.5
		Input.parse_input_event(event)
		await _frames(2)


func _view(inv: RefCounted, slot: int) -> Vector2:
	for node in _world.menu._root.find_children("*", "Button", true, false):
		if node.get("inv") == inv and node.slot == slot:
			return node.get_global_rect().get_center()
	return Vector2.ZERO


func _test_drag() -> void:
	_inv.reset()
	_inv.add("wood", 300)
	_inv.add("stone", 50)
	var bag: RefCounted = _inv.bag()
	_world.menu.open("bag")
	await _frames(2)
	await _drag(_view(bag, 6), _view(bag, 20))
	_check(bag.at(20).get("id") == "wood" and bag.at(6).is_empty(), "the mouse drags a stack to another slot")
	await _drag(_view(bag, 20), _view(bag, 7))
	_check(bag.at(7).get("id") == "wood" and bag.at(20).get("id") == "stone", "onto another item they swap")
	await _drag(_view(bag, 7), _view(bag, 3))
	_check(bag.at(3).get("id") == "wood", "and onto the belt")
	_world.menu.slot_clicked(bag, 3)
	_world.menu._on_split()
	await _frames(2)
	_check(bag.at(3)["count"] == 150 and _inv.count("wood") == 300, "the split button halves it")
	_inv.sort_bag()
	_check(bag.at(6).get("id") == "wood" and bag.at(7).get("id") == "stone" and bag.at(3)["count"] == 150, "sorting tidies the bag, not the belt")
	_world.menu.slot_quick(bag, 6)
	_check(bag.at(3)["count"] == 300, "a quick move joins the stack on the belt")
	_world.menu.close()
	var box: Node3D = _world.add_structure("Box", _player.global_position + Vector3(1, 0, 0), 0.0)
	box.interact()
	await _frames(2)
	await _drag(_view(bag, 3), _view(box.storage, 5))
	_check(box.storage.at(5).get("count") == 300 and _inv.count("wood") == 0, "a stack is dragged into the box")
	_world.menu.close()
	box.free()
	_no_errors("dragging")


## The houses are real rooms: walk in through the open door.
func _test_enter_cabin() -> void:
	var cabin: Node3D = _world.get_node("Cabin")
	_player.global_position = cabin.to_global(Vector3(0.95, 0.6, 5.0))
	_player.rotation.y = cabin.rotation.y
	await _frames(15)
	Input.action_press("move_forward")
	await _frames(60)
	Input.action_release("move_forward")
	var inside: Vector3 = cabin.to_local(_player.global_position)
	_check(inside.z < 1.5 and absf(inside.x) < 3.0, "the player can walk into a cabin %s" % inside)
	# The station forecourt can be walked onto as well.
	var station: Node3D = _world.get_node("PetrolStation")
	_player.global_position = station.to_global(Vector3(-6.0, 0.5, 9.0))
	_player.rotation.y = station.rotation.y
	await _frames(15)
	Input.action_press("move_forward")
	await _frames(60)
	Input.action_release("move_forward")
	var on_pad: Vector3 = station.to_local(_player.global_position)
	_check(on_pad.z < 6.0, "the player can walk onto the station %s" % on_pad)
	_player.global_position = _player._spawn_pos
	await _frames(5)
	_no_errors("the landmarks")


## Same seed, same world — the save files will depend on it.
func _test_same_world() -> void:
	var second: Node = load("res://scenes/world/world.tscn").instantiate()
	second.save_key = KEY
	root.add_child(second)
	var spots := [[], []]
	for i in 2:
		for child in [_world, second][i].get_children():
			if child.has_method("gather"):
				spots[i].append(child.position.snapped(Vector3.ONE * 0.01))
	second.queue_free()
	await _frames(2)
	var missing := 0
	for spot in spots[0]:
		if not spots[1].has(spot):
			missing += 1
	_check(spots[1].size() >= 200 and missing == 0, "the same seed builds the same world (%d nodes)" % spots[1].size())
	_player.global_position = _player._spawn_pos
	_no_errors("a second world")


func _test_stamina() -> void:
	_player.stamina = 100.0
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await _frames(30)
	_check(_player._is_sprinting and _player.stamina < 99.0, "sprinting costs stamina (%.0f)" % _player.stamina)
	_player.stamina = 5.0
	await _frames(5)
	_check(not _player._is_sprinting, "an exhausted player cannot sprint")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await _frames(5)
	_no_errors("sprinting")


func _test_pause() -> void:
	await _press("ui_cancel")
	_check(paused, "Esc pauses the game")
	await _press("ui_cancel")
	_check(not paused, "Esc again resumes it")
	_no_errors("the pause menu")


func _test_regrow() -> void:
	_player.global_position = _player._spawn_pos
	var id := 0
	var tree: Node = _world._live_nodes[id]
	for i in 5:
		tree.gather()
	await _frames(5)
	_check(_world.regrowing.has(id), "a felled tree is counted as gone")
	_world.regrowing[id] = 0.01
	await _frames(5)
	_check(_world._live_nodes.has(id) and _world._live_nodes[id] != tree, "the tree grows back")
	_no_errors("growing back")


## The whole point: close the game, open it again, everything is there.
func _test_save_and_continue() -> void:
	for node in _world.structures():
		if node.get_meta("structure") == "sack":
			node.free()
	_inv.reset()
	_inv.grant_backpack()
	_inv.add("wood", 123)
	_inv.add("stone_hatchet", 1)
	_inv.move_slot(_inv.bag(), _inv.bag().find("stone_hatchet"), _inv.bag(), 4)
	_player.choose(4)
	_inv.add("hide_vest")
	_inv.put_on(_inv.bag().find("hide_vest"))
	_player.set_look({"woman": true, "skin": 2, "hair": 1, "beard": false})
	var house: int = _world.pieces().size()
	_world.pieces()[0].set_tier("Stone", 321.0)
	_world.add_structure("Tent", Vector3(-8, 4, 8), 0.0)
	_world.add_structure("Bonfire", Vector3(0, 4, 9), 0.0)
	for i in 5:
		_world._live_nodes[3].gather()
	await _frames(3)
	_world.day = 4
	_world._time_of_day = 0.42
	_player.global_position = Vector3(5, 4, -6)
	_player.rotation.y = 1.2
	_player.hunger = 44.0
	_player.thirst = 55.0
	_world.quests.step = 9
	_world.weather.state.load_data({"id": "fog", "left": 77})
	_world.places["lab"].boxes[0].storage.items.clear()
	_world.places["lab"].boxes[0].left = 500.0
	_check(_world.save_game(), "the game can be saved")
	_world.free()
	_inv.reset()

	# Not a preload: the script needs the autoloads, which this file loads before.
	load("res://scripts/world/world.gd").continue_saved = true
	_world = load("res://scenes/world/world.tscn").instantiate()
	_world.save_key = KEY
	root.add_child(_world)
	_world.wildlife.enabled = false
	_world.weather.frozen = true
	_player = _world.get_node("Player")
	_hud = _world.get_node("HUD")
	await _frames(3)
	_check(_inv.count("wood") == 123 and _inv.count("stone_hatchet") == 1 and _inv.capacity == 36, "the bag is back")
	_check(_player.belt_slot == 4 and _player.hand() == "stone_hatchet", "with the same tool in the hand")
	_check(_inv.wear.ids() == ["hide_vest"] and _player.look["woman"] and _player.look["skin"] == 2, "the same look and clothes")
	_check(_world.quests.step == 9 and _world.weather.state.id == "fog", "the goal and the weather too")
	_check(not _world.places["lab"].boxes[0].visible and _world.places["lab"].boxes[1].visible, "an emptied crate stays empty")
	_check(_world.day == 4 and absf(_world._time_of_day - 0.42) < 0.01, "the day and the time are back")
	_check(Vector2(_player.global_position.x - 5, _player.global_position.z + 6).length() < 0.5
			and absf(_player.rotation.y - 1.2) < 0.01, "the player stands where he was")
	_check(absf(_player.hunger - 44.0) < 1.0 and absf(_player.thirst - 55.0) < 1.0, "hunger and thirst are back")
	var kinds := {}
	for s in _world.structures():
		kinds[s.get_meta("structure")] = s
	_check(kinds.size() == 4 and kinds["Box"].storage.count("cloth") == 9, "tent, bonfire and the filled box are back")
	_check(_world.pieces().size() == house and _world.rules.slots.size() == house, "all %d pieces of the house are back" % house)
	var stone := 0
	var door_open := false
	var stocked := 0
	for piece in _world.pieces():
		stone += int(piece.tier == "Stone" and piece.health == 321.0)
		door_open = door_open or (piece.has_door and piece.is_open)
		if piece.storage:
			stocked = piece.storage.count("stone")
	_check(stone == 1 and door_open and stocked == 55, "with tier, health, open door and cupboard")
	_check(_world.regrowing.has(3) and not _world._live_nodes.has(3), "the felled tree is still gone")
	_no_errors("saving and loading")


func _test_menu() -> void:
	_world.free()
	var menu: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	menu.save_key = KEY
	root.add_child(menu)
	_check(menu.continue_button.visible and "4" in menu.continue_button.text, "the menu offers to continue day 4")
	menu._on_start_pressed()
	_check(not SaveSystem.read(KEY).is_empty(), "one press on New Game does not delete the save")
	menu.free()
	SaveSystem.erase(KEY)
	menu = load("res://scenes/ui/main_menu.tscn").instantiate()
	menu.save_key = KEY
	root.add_child(menu)
	_check(not menu.continue_button.visible, "no Continue without a save")
	menu.free()
	_no_errors("the menu")


func _test_night() -> void:
	_player.temperature = 80.0
	_world._time_of_day = 0.6
	await _frames(60)
	_check(_player.temperature < 80.0, "the night is cold (%.1f)" % _player.temperature)
	var fire: Node3D = load("res://scenes/world/bonfire.tscn").instantiate()
	_world.add_child(fire)
	fire.global_position = _player.global_position
	var before: float = _player.temperature
	await _frames(30)
	_check(_player.temperature > before, "a bonfire warms the player")
	fire.queue_free()
	_world._time_of_day = 0.25
	await _frames(2)
	_check(_world.sun.global_basis.z.y > 0.9, "the noon sun shines from above")
	_check(_hud.thirst_bar.value > 0.0 and _hud.stamina_bar.value > 0.0 and _hud.temperature_bar.value > 0.0,
			"the HUD shows thirst, stamina and warmth")
	_no_errors("the night")


# --- the player's own controls ---

func _mouse(button: MouseButton, at := Vector2(5, 5)) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		Input.parse_input_event(event)
		await _frames(3)


func _test_keys() -> void:
	_check(_controls.event_of("interact").button_index == MOUSE_BUTTON_RIGHT, "the right mouse button interacts")
	var names := {}
	for action in _controls.ACTIONS:
		names[_controls.key_name(action)] = true
	_check(names.size() == _controls.ACTIONS.size(), "every action starts with a key of its own")

	var menu: Node = load("res://scripts/ui/controls_menu.gd").open_in(_world)
	menu._on_tab("keys")
	menu._on_key_pressed("inventory")
	await _key(KEY_I)
	_check(_controls.event_of("inventory").physical_keycode == KEY_I and menu.waiting == "", "the bag moves to I")
	menu._on_key_pressed("jump")
	await _key(KEY_I)
	_check(_controls.event_of("jump").physical_keycode == KEY_I and _controls.event_of("inventory").physical_keycode == KEY_SPACE,
			"a key that is taken swaps the two actions")
	menu._on_key_pressed("heal")
	await _key(KEY_5)
	_check(_controls.event_of("heal").physical_keycode == KEY_B and "محجوزة" in menu.note, "the numbers stay with the build pieces")
	menu._on_key_pressed("heal")
	await _key(KEY_ESCAPE)
	_check(_controls.event_of("heal").physical_keycode == KEY_B and menu.is_inside_tree(), "Esc cancels the choice only")
	menu._on_key_pressed("heal")
	await _mouse(MOUSE_BUTTON_MIDDLE)
	_check(_controls.event_of("heal") is InputEventMouseButton, "a mouse button can be chosen")
	await _key(KEY_ESCAPE)
	_check(not is_instance_valid(menu) and not paused, "Esc closes the screen")
	await _key(KEY_SPACE)
	_check(_world.menu.mode == "bag", "the new key works in the game")
	await _key(KEY_SPACE)

	# A new start of the game reads the file.
	_controls._set_event("jump", _controls._first["jump"])
	_controls._set_event("inventory", _controls._first["inventory"])
	_controls.load_file()
	_check(_controls.event_of("jump").physical_keycode == KEY_I, "the keys are remembered")
	var file := FileAccess.open(_controls.path, FileAccess.WRITE)
	file.store_string("[keys]\njump=\"key:69\"\ninventory=\"key:69\"\nheal=\"rubbish\"\n[settings]\nbutton_size=\"big\"\nlayout={\"jump\": 7, \"nothing\": Vector3(1, 1, 1)}\n")
	file.close()
	_controls.reset_keys.call_deferred()
	_controls.load_file()
	_check(_controls.layout.is_empty() and _controls.button_size == 1.0, "a damaged file changes nothing")
	await _frames(2)
	_check(_controls.event_of("jump").physical_keycode == KEY_SPACE, "the first keys come back")
	_no_errors("the keys")


func _finger(index: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)
	await _frames(3)


func _slide(index: int, at: Vector2, by: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = root.get_final_transform() * at
	event.relative = root.get_final_transform().basis_xform(by)
	Input.parse_input_event(event)
	await _frames(2)


func _touch_layer() -> Node:
	for child in _world.get_children():
		if child.has_method("_push_stick"):
			return child
	return null


func _button(id: String) -> Vector2:
	return _touch_layer().buttons[id].position


func _tap(id: String) -> void:
	var at := _button(id)
	await _finger(5, at, true)
	await _finger(5, at, false)


func _test_touch() -> void:
	_inv.reset()
	var touch := _touch_layer()
	_player.global_position = _player._spawn_pos
	await _frames(10)
	_check(not touch.visible, "no phone buttons with a keyboard")
	await _finger(0, Vector2(700, 200), true)
	await _finger(0, Vector2(700, 200), false)
	_check(_controls.touch and touch.visible and not _hud._keys.visible, "the first finger brings the phone buttons")
	var screen: Rect2 = root.get_visible_rect()
	for page in ["play", "build"]:
		var clash := ""
		for a in _controls.BUTTONS:
			var one: Dictionary = _controls.spot(a, screen)
			if not screen.grow(-one["r"] + 0.5).has_point(one["at"]):
				clash += a + " outside "
			for b in _controls.BUTTONS:
				if a < b and _controls.BUTTONS[a]["page"] in ["both", page] and _controls.BUTTONS[b]["page"] in ["both", page]:
					var two: Dictionary = _controls.spot(b, screen)
					if one["at"].distance_to(two["at"]) < one["r"] + two["r"]:
						clash += "%s/%s " % [a, b]
		_check(clash.is_empty(), "the buttons fit side by side (%s) %s" % [page, clash])

	# Walking: half a push is slower than a full one, and it stops with the finger.
	var home := _button("stick")
	var r: float = touch.buttons["stick"].radius
	await _finger(0, home, true)
	await _slide(0, home + Vector2(0, -r * 0.5), Vector2(0, -r * 0.5))
	await _frames(10)
	var slow := Vector2(_player.velocity.x, _player.velocity.z).length()
	await _slide(0, home + Vector2(0, -r * 2.0), Vector2(0, -r * 1.5))
	await _frames(10)
	var fast := Vector2(_player.velocity.x, _player.velocity.z).length()
	_check(slow > 1.0 and slow < fast * 0.7 and fast > 4.0, "the stick walks slowly and fast (%.1f, %.1f)" % [slow, fast])
	await _tap("sprint")
	await _frames(10)
	_check(Vector2(_player.velocity.x, _player.velocity.z).length() > 7.0, "one touch keeps running")
	# A second finger looks around at the same time.
	var turn: float = _player.rotation.y
	await _finger(1, Vector2(900, 250), true)
	await _slide(1, Vector2(1000, 250), Vector2(100, 0))
	_check(absf(angle_difference(turn, _player.rotation.y)) > 0.2 and _player.stick.length() > 0.9, "the other finger looks around")
	await _finger(1, Vector2(1000, 250), false)
	await _finger(0, home, false)
	await _frames(20)
	_check(Vector2(_player.velocity.x, _player.velocity.z).length() < 0.2 and not Input.is_action_pressed("sprint"), "without the thumb the player stops")

	# Hitting: holding the button goes on by itself.
	var tree: Node3D
	for child in _world.get_children():
		if child.has_method("gather") and child.kind == 0:
			tree = child
			break
	_player.global_position = tree.global_position + Vector3(0, 0.3, 2.4)
	_player.rotation.y = 0.0
	_player.camera_pivot.rotation.x = 0.0
	await _frames(30)
	await _tap("attack")
	var once: int = _inv.count("wood")
	await _frames(40)
	_check(once > 0 and _inv.count("wood") == once, "a short touch hits once (%d wood)" % once)
	await _finger(2, _button("attack"), true)
	await _frames(70)
	await _finger(2, _button("attack"), false)
	_check(_inv.count("wood") >= once * 3, "holding the button keeps hitting (%d wood)" % _inv.count("wood"))

	await _finger(0, home, true)
	await _slide(0, home + Vector2(0, -r), Vector2(0, -r))
	await _tap("inventory")
	_check(_world.menu.mode == "bag" and not touch.visible and _player.stick == Vector2.ZERO, "the bag opens and the walking stops")
	await _finger(0, home, false)
	_world.menu._tab = "all"
	for page in ["bag", "craft"]:
		_world.menu.open(page)
		await _frames(2)
		_check(root.get_visible_rect().encloses(_world.menu._root.get_child(0).get_global_rect()), "the %s fits on a phone" % page)
	var scroll: ScrollContainer = _world.menu._scroll
	_check(scroll.get_child(0).size.y > scroll.size.y, "there is more to craft further down")
	scroll.scroll_vertical = 60
	_world.menu._on_recipe("torch")
	await _frames(3)
	_check(_world.menu._scroll.scroll_vertical == 60, "choosing a card keeps the place in the list")
	_world.menu.close()
	await _frames(3)
	await _tap("pause")
	_check(paused, "the pause button works")
	_controls.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)
	_check(not paused, "the back button of the phone goes back")
	await _frames(3)
	_player.choose(-1)
	_player.thirst = 40.0
	_inv.add("water", 1)
	var at: Vector2 = _hud._slots.get_child(_inv.bag().find("water")).get_global_rect().get_center()
	await _finger(4, at, true)
	await _finger(4, at, false)
	_check(_player.hand() == "water" and touch.buttons["attack"].caption == "استخدم", "a finger chooses the water on the belt")
	await _tap("attack")
	_check(_player.thirst > 45.0 and not _inv.has("water"), "and the big button drinks it")
	for id in touch.buttons:
		for view in _hud._slots.get_children():
			if touch.buttons[id].visible and touch.buttons[id].covers(view.get_global_rect().get_center()):
				_check(false, "%s lies on the belt" % id)
	_no_errors("the phone buttons")


func _test_touch_building() -> void:
	_player.choose(-1)
	_inv.add("building_plan")
	_inv.add("wood", 100)
	var before: int = _world.pieces().size()
	await _look_at(Vector3(12, _world.terrain.height_at(12, 15), 15), Vector3(12, _world.terrain.height_at(12, 12), 12))
	await _tap("build_open")
	_check(_player.builder.active and _touch_layer().buttons["build_exit"].visible, "the build button starts building")
	await _tap("pieces")
	_check(_player.builder.wheel.visible, "the pieces button opens the wheel")
	var top: Vector2 = root.get_visible_rect().get_center() + Vector2(0, -200)
	await _finger(3, top, true)
	await _finger(3, top, false)
	_check(_player.builder.selected == "foundation", "a finger chooses the piece")
	var turned: int = _player.builder._turn
	await _tap("turn_piece")
	_check(_player.builder._turn != turned, "the turn button works")
	var fits: bool = _player.builder.reason.is_empty()
	await _tap("attack")
	_check(not fits or _world.pieces().size() == before + 1, "the big button places the piece")
	_check(fits, "there is room for the test %s" % _player.builder.reason)
	await _tap("build_exit")
	_check(not _player.builder.active, "the exit button stops building")

	# The hammer buttons only appear in front of a piece.
	_check(not _touch_layer().buttons["upgrade_build"].visible, "no upgrade button without a hammer")
	_inv.add("hammer")
	_inv.add("wood", 300)
	await _frames(5)
	_check(_touch_layer().buttons["upgrade_build"].visible, "the hammer brings the upgrade button")
	var wood: int = _inv.count("wood")
	await _tap("upgrade_build")
	_check(_inv.count("wood") == wood - 200, "a touch upgrades the piece")
	await _tap("demolish")
	_check(_world.pieces().size() == before + 1, "one touch does not demolish")
	await _tap("demolish")
	_check(_world.pieces().size() == before, "the second one does")
	_no_errors("building with fingers")


func _drag_to(menu: Node, id: String, to: Vector2) -> void:
	var from: Vector2 = menu._shown[id].position
	for step in 3:
		var event: InputEventMouse = InputEventMouseMotion.new() if step == 1 else InputEventMouseButton.new()
		if step != 1:
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = step == 0
		event.device = InputEvent.DEVICE_ID_EMULATION
		event.position = root.get_final_transform() * (from if step == 0 else to)
		event.global_position = event.position
		Input.parse_input_event(event)
		await _frames(2)


func _test_arrange() -> void:
	var menu: Node = load("res://scripts/ui/controls_menu.gd").open_in(_world)
	menu._on_tab("phone")
	menu._open_editor()
	var target := Vector2(700, 100)
	await _drag_to(menu, "jump", target)
	_check(_controls.spot("jump", root.get_visible_rect())["at"].distance_to(target) < 2.0, "a button can be dragged")
	await _drag_to(menu, "jump", menu._shown["attack"].position)
	_check(_controls.spot("jump", root.get_visible_rect())["at"].distance_to(target) < 2.0 and "مشغول" in menu.note, "but not onto another one")
	var r: float = _controls.spot("jump", root.get_visible_rect())["r"]
	menu._resize(0.1)
	_check(_controls.spot("jump", root.get_visible_rect())["r"] > r, "and it can be made bigger")
	await _drag_to(menu, "jump", Vector2(5000, -900))
	var s: Dictionary = _controls.spot("jump", root.get_visible_rect())
	_check(root.get_visible_rect().encloses(Rect2(s["at"] - Vector2.ONE * s["r"], Vector2.ONE * s["r"] * 2.0).grow(-0.5)), "it can not leave the screen")
	menu._leave_editor(false)
	_check(_controls.layout.is_empty(), "cancel keeps the old places")
	menu._open_editor()
	await _drag_to(menu, "jump", target)
	menu._leave_editor(true)
	menu.close()
	_controls.layout = {}
	_controls.load_file()
	_controls.touch = true
	_controls.changed.emit()
	await _frames(5)
	_check(_button("jump").distance_to(target) < 2.0, "the new place is remembered")
	_player.global_position = _player._spawn_pos
	await _frames(20)
	await _finger(1, target, true)
	await _frames(3)
	_check(_player.velocity.y > 1.0, "and the button works there")
	await _finger(1, target, false)
	_controls.set_left_handed(true)
	_check(_controls.spot("stick", root.get_visible_rect())["at"].x > root.get_visible_rect().size.x * 0.5, "left-handed: the stick is on the right")
	_controls.reset_touch()
	await _key(KEY_P)
	_check(not _controls.touch, "a real key hides the phone buttons")
	_no_errors("arranging the buttons")
