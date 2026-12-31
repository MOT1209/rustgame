extends SceneTree
## Headless PLAY test: opens the real world scene, presses the real keys and
## fails on ANY script error — the unit suites only cover scripts/core.
##
##   godot --headless --path rust-1 --script res://tests/play_test.gd
##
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


const KEY := "play_test"  # never the player's own save
const SaveSystem := preload("res://scripts/core/save_system.gd")

var _catcher := ErrorCatcher.new()
var _failed := 0
var _passed := 0
var _world: Node
var _player: Node
var _hud: Node
var _inv: Node


func _initialize() -> void:
	OS.add_logger(_catcher)
	_run()


func _run() -> void:
	await process_frame
	_inv = root.get_node("Inventory")
	SaveSystem.erase(KEY)
	_world = load("res://scenes/world/world.tscn").instantiate()
	_world.save_key = KEY
	root.add_child(_world)
	await _frames(30)
	_player = _world.get_node("Player")
	_hud = _world.get_node("HUD")
	_no_errors("the world opens")

	await _test_bag()
	await _test_build_keys()
	_test_bag_size()
	_test_food_and_water()
	await _test_death()
	await _test_stamina()
	await _test_world_edge()
	await _test_gather_by_hand()
	await _test_enter_cabin()
	await _test_same_world()
	await _test_night()
	await _test_pause()
	await _test_regrow()
	await _test_save_and_continue()
	await _test_menu()

	print("")
	print("%s — %d passed, %d failed." % ["ALL GREEN" if _failed == 0 else "FAILED", _passed, _failed])
	quit(0 if _failed == 0 else 1)


# --- helpers ---

func _frames(n: int) -> void:
	for i in n:
		await physics_frame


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
	_check(_hud.inventory_panel.visible, "T opens the bag")
	_check("Wood" in _hud.inventory_label.text and "7" in _hud.inventory_label.text, "the bag lists the wood")
	await _press("inventory")
	_check(not _hud.inventory_panel.visible, "T closes the bag again")
	_no_errors("the bag")


func _test_build_keys() -> void:
	await _press("build_open")
	_check(_player.build_mode, "Q opens the build mode")
	await _press("build_slot_2")
	_check(_player.blueprint_index == 1, "2 selects the tent")
	await _press("build_slot_1")
	await _press("build_open")
	_check(not _player.build_mode, "Q closes the build mode")
	_no_errors("the build keys")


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
	for s in _world.structures():
		s.free()
	_world.add_structure("Wall", Vector3(8, 5, 8), 0.7, "Stone", 321.0)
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
	_check(_inv.count("wood") == 123 and _inv.count("stone_hatchet") == 1 and _inv.capacity == 30, "the bag is back")
	_check(_world.day == 4 and absf(_world._time_of_day - 0.42) < 0.01, "the day and the time are back")
	_check(Vector2(_player.global_position.x - 5, _player.global_position.z + 6).length() < 0.5
			and absf(_player.rotation.y - 1.2) < 0.01, "the player stands where he was")
	_check(absf(_player.hunger - 44.0) < 1.0 and absf(_player.thirst - 55.0) < 1.0, "hunger and thirst are back")
	var kinds := {}
	for s in _world.structures():
		kinds[s.get_meta("structure")] = s
	_check(kinds.size() == 3 and kinds["Wall"].tier == "Stone" and kinds["Wall"].health == 321.0
			and absf(kinds["Wall"].rotation.y - 0.7) < 0.01, "the wall, tent and bonfire are back")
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
