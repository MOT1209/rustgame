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


var KEY := "play_test"  # never the player's own save
const SaveSystem := preload("res://scripts/core/save_system.gd")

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
	_world = load("res://scenes/world/world.tscn").instantiate()
	_world.save_key = KEY
	root.add_child(_world)
	await _frames(30)
	_player = _world.get_node("Player")
	_hud = _world.get_node("HUD")
	_no_errors("the world opens")
	_check(_inv.bag().at(0).get("id") == "rock" and _player.hand() == "rock", "a new game begins with the stone on the belt and in the hand")
	_check(_player._hands.item == "rock" and _player._hands._node != null, "and it is seen")
	await _key(KEY_1)
	_check(_player.hand() == "" and _player._hands._node == null and _inv.has("rock"), "1 puts it away, the hand is empty")
	for i in 7:
		_player._next_slot(-1)
	_check(_player.belt_slot == -1, "the wheel also passes the empty hand")
	await _key(KEY_1)
	_check(_player.hand() == "rock", "1 takes it again")
	var closest := INF
	for node: Node3D in _world._live_nodes.values():
		closest = minf(closest, node.global_position.distance_to(_player.global_position))
	_check(closest > 6.0, "no tree stands where the game begins (%.1f m)" % closest)
	_world.wildlife.enabled = false  # nothing bites while the rest is tested
	_world.wildlife.clear()
	_player.place_at(Vector3(0, _world.terrain.height_at(0, 0) + 0.2, 0))
	await _frames(20)

	await _tests()
	DirAccess.remove_absolute(_controls.path)

	print("")
	print("%s — %d passed, %d failed." % ["ALL GREEN" if _failed == 0 else "FAILED", _passed, _failed])
	quit(0 if _failed == 0 else 1)


## adventure_test.gd plays other things in the same way.
func _tests() -> void:
	_test_arabic_screen()
	await _test_bag()
	await _test_crafting()
	_test_bag_size()
	_test_food_and_water()
	await _test_death()
	await _test_house()
	await _test_storage()
	await _test_nothing_lost()
	await _test_messages()
	await _test_stamina()
	await _test_world_edge()
	await _test_gather_by_hand()
	await _test_belt()
	await _test_drag()
	await _test_enter_cabin()
	await _test_same_world()
	await _test_night()
	await _test_pause()
	await _test_regrow()
	await _test_keys()
	await _test_touch()
	await _test_touch_building()
	await _test_arrange()
	await _test_save_and_continue()
	await _test_menu()


# --- helpers ---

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
	menu.recipe = "bow"
	menu.amount = 1
	_inv.add("wood", 300)
	_inv.add("cloth", 100)
	_check(menu.start_job(), "a bow needs no bench")
	menu._cancel_job()
	menu.recipe = "sword"
	_inv.add("frag", 500)
	_inv.add("hqm", 50)
	_inv.add("leather", 50)
	_check(not menu.start_job(), "a sword needs an anvil")
	var anvil: Node = _world.add_structure("Anvil", _player.global_position + Vector3(2, 0, 0), 0.0)
	_check(menu.start_job(), "and next to one it can be made")
	menu._cancel_job()
	anvil.free()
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
func _wheel(by: Vector2) -> void:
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
	await _wheel(Vector2(90, -90))
	_check(b.selected == "wall", "the wheel selects the wall (%s)" % b.selected)
	var ground: float = _world.terrain.height_at(0, 0)
	await _look_at(Vector3(0, ground + 0.1, 4.5), Vector3(0, ground, 0))
	_check(not b.place(), "no wall without a foundation")
	await _wheel(Vector2(0, -90))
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
		var scrolls := not node.find_parent("*ScrollContainer*") == null
		outside += int(not scrolls and not screen.encloses(node.get_global_rect()))
	_check(outside == 0, "the crafting buttons are on the screen in Arabic (%d outside)" % outside)
	_world.menu.close()


func _test_nothing_lost() -> void:
	# Hitting a tree with a nearly full stack.
	var tree: Node
	for node in _world._live_nodes.values():
		if node.kind == 0 and node.hits_left == 5:
			tree = node
			break
	_inv.reset()
	_inv.add("wood", 29995)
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
	cupboard.storage.load_array([{"id": "wood", "count": 500, "slot": 0}, {"id": "spear", "count": 1, "slot": 1, "wear": 70}])
	var box: Node3D = _world.add_structure("Box", Vector3(10, base, -5), 0.0)
	await _frames(3)
	var before: Array = _world.structures()
	_world.remove_piece(ground)
	await _frames(3)
	var spare: Node3D
	for node in _world.structures():
		if not node in before:
			spare = node
	_check(_inv.count("wood") == 29800, "a broken cupboard puts nothing into the bag from afar")
	_check(spare != null and spare.storage.count("wood") == 500 and spare.storage.at(1).get("wear") == 70, "it leaves everything in a bag, as worn as it was")
	_check(spare != null and absf(spare.position.y - _world.terrain.height_at(spare.position.x, spare.position.z)) < 0.4, "which lies on the ground")
	_check(absf(box.position.y - _world.terrain.height_at(10, -5)) < 0.3, "a box falls with its floor (%.1f)" % box.position.y)
	box.free()
	if spare:
		spare.free()

	# The hammer does not destroy what the bag can not take.
	_inv.reset()
	_inv.add("hammer")
	for id in load("res://scripts/core/items.gd").registry():
		if _inv.used_slots() < _inv.capacity and id != "campfire":
			_inv.add(id)
	var fire: Node3D = _world.add_structure("Bonfire", _player.global_position + Vector3(0, 0, -30), 0.0)
	_player.builder._target = fire
	_player.builder._demolish_wait = 1.0
	_check(not _player.builder.demolish() and not fire.is_queued_for_deletion(), "a full bag keeps the campfire standing")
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
	_check(_player.hand() == "stone_hatchet" and _player._hands.item == "stone_hatchet", "1 takes the hatchet into the hand")
	_check(_hud._in_hand.text == "فأس حجري", "its name stands above the belt")
	var tree: Node
	for node in _world._live_nodes.values():
		if node.kind == 0 and node.hits_left == 5:
			tree = node
			break
	_player._gather_from(tree)
	_check(_inv.count("wood") == 24, "the hatchet in the hand doubles the wood")
	await _key(KEY_1)
	_check(_player.hand() == "", "1 again puts it away")
	_said.clear()
	_player._told_about_tools = false
	_player._gather_from(tree)
	_check(_inv.count("wood") == 36 and "أمسك" in _said[-1], "in the bag it does not, and the game says so")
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
	_inv.reset()
	_inv.grant_backpack()
	_inv.add("wood", 123)
	_inv.add("stone_hatchet", 1)
	_inv.move_slot(_inv.bag(), _inv.bag().find("stone_hatchet"), _inv.bag(), 4)
	_player.choose(4)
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
	_check(_world.save_game(), "the game can be saved")
	_world.free()
	_inv.reset()

	# Not a preload: the script needs the autoloads, which this file loads before.
	load("res://scripts/world/world.gd").continue_saved = true
	_world = load("res://scenes/world/world.tscn").instantiate()
	_world.save_key = KEY
	root.add_child(_world)
	_player = _world.get_node("Player")
	_hud = _world.get_node("HUD")
	await _frames(3)
	_check(_inv.count("wood") == 123 and _inv.count("stone_hatchet") == 1 and _inv.capacity == 36, "the bag is back")
	_check(_player.belt_slot == 4 and _player.hand() == "stone_hatchet", "with the same tool in the hand")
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
	var picked := []
	menu._on_start_pressed()
	var who: Node = menu.get_child(-1)
	who.chosen.disconnect(menu._start_new)
	who.chosen.connect(func(look: Dictionary) -> void: picked.append(look))
	who._pick("woman", true)
	who._pick("hair", 2)
	_check(_has_text(who, "من أنت؟") and not _has_text(who, "اللحية"), "a new game asks who you are")
	who._start()
	_check(picked == [{"woman": true, "skin": 0, "hair": 2, "beard": true}], "and keeps the answer")
	menu.free()
	_no_errors("the menu")


func _test_night() -> void:
	_player.temperature = 80.0
	_world._time_of_day = 0.6
	await _frames(60)
	_check(_player.temperature < 80.0, "the night is cold (%.1f)" % _player.temperature)
	var fire: Node3D = _world.add_structure("Bonfire", _player.global_position, 0.0)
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
	# The browser of a phone sends mouse events as well.
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(0, -200)
	var pitch: float = _player.camera_pivot.rotation.x
	_player._unhandled_input(mouse)
	_check(_player.camera_pivot.rotation.x == pitch, "the mouse events of a finger do not turn the head")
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
	var top: Vector2 = root.get_visible_rect().get_center() + Vector2(0, -180)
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
