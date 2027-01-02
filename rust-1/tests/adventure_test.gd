extends "res://tests/play_test.gd"
## Plays the adventure: animals, weapons, clothes, night, death, the trader
## and the radio tower. Opens the world like play_test.gd does.
##
##   godot --headless --fixed-fps 60 --path rust-1 --script res://tests/adventure_test.gd

var _terrain: Node


func _init() -> void:
	KEY = "adventure_test"  # both can run at the same time

func _tests() -> void:
	_terrain = _world.terrain
	await _test_wolf()
	await _test_bow()
	await _test_pistol()
	await _test_animals()
	await _test_mask()
	await _test_attack()
	await _test_clothes()
	await _test_cooking()
	await _test_iron_tools()
	await _test_fences()
	await _test_raider_breaks_wall()
	await _test_bed()
	await _test_sleep_and_raid()
	await _test_fire()
	await _test_sickness()
	await _test_bag_at_death()
	await _test_rotten_food()
	await _test_night_pack()
	await _test_wear()
	await _test_guard()
	await _test_outposts()
	await _test_weather()
	await _test_map()
	await _test_trader()
	await _test_story()
	await _test_scenery()
	await _test_settings()
	await _test_full_bag()
	await _test_drop()
	await _test_built_over()
	await _test_placing_limits()
	await _test_save()


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, _terrain.height_at(x, z) + 0.1, z)


func _heal() -> void:
	for value in ["health", "hunger", "thirst", "stamina", "temperature"]:
		_player.set(value, 100.0)
	_player.bleeding = 0.0


## A creature in front of the player, who stands at the camp and looks at it.
func _meet(kind: String, away: float) -> Node3D:
	_heal()
	_world.wildlife.clear()
	await _frames(2)
	var beast: Node3D = _world.wildlife.spawn(kind, _ground(0, -away))
	await _look_at(_ground(0, 0), _ground(0, -away) + Vector3(0, beast.def["size"].y * 0.5, 0))
	return beast


## Stops an animal where it was spawned: a shy one has already run on.
func _hold_still(beast: Node3D, away: float) -> void:
	beast.set_physics_process(false)
	beast.global_position = _ground(0, -away)
	await _frames(2)


func _test_wolf() -> void:
	_inv.reset()
	_inv.add("spear")
	_player.choose(0)
	var wolf := await _meet("wolf", 2.2)
	_player._hit_wait = 0.0
	var hits := 0
	while not wolf.dead and hits < 12:
		await _look_at(_player.global_position, wolf.global_position + Vector3(0, 0.5, 0))
		_player._hit_wait = 0.0
		await _press("attack")
		await _frames(12)
		hits += 1
	_check(wolf.dead and hits <= 4, "a spear kills a wolf (%d blows)" % hits)
	_check(wolf.prompt() != "" and wolf.collision_layer == 4, "the dead wolf can be searched")
	wolf.interact()
	_check(_inv.count("raw_meat") > 0 and _inv.count("leather") > 0, "it gives meat and leather")
	_no_errors("the wolf")


func _test_bow() -> void:
	_inv.reset()
	_inv.add("bow")
	_player.choose(0)
	var deer := await _meet("deer", 8.0)
	await _hold_still(deer, 8.0)
	_said.clear()
	await _press("attack")
	_check("سهم" in " ".join(_said), "a bow without arrows says so")
	_inv.add("arrow", 5)
	var event := InputEventAction.new()
	event.action = "attack"
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(45)
	_check(_player.combat.pulled() > 0.95, "the bow is drawn")
	_check(_inv.count("arrow") == 5, "the arrow is still there")
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await _frames(45)
	_check(_inv.count("arrow") == 4 and deer.health < deer.def["health"], "the arrow flies and hits (%.0f)" % deer.health)
	_no_errors("the bow")


func _test_pistol() -> void:
	_inv.reset()
	_inv.add("pistol")
	_inv.add("ammo", 3)
	_player.choose(0)
	var deer := await _meet("deer", 20.0)
	await _hold_still(deer, 20.0)
	await _press("attack")
	await _frames(10)
	_check(_inv.count("ammo") == 2 and deer.health < deer.def["health"], "a bullet hits from far away (%.0f)" % deer.health)
	_check(_inv.bag().at(0).get("wear") == 1, "the pistol wears out")
	await _shoot_from_behind(6.0)
	await _shoot_from_behind(20.0)
	_inv.consume("ammo", 2)
	await _frames(40)
	_said.clear()
	await _press("attack")
	_check("رصاص" in " ".join(_said), "without bullets it says so")
	_world.wildlife.clear()
	_no_errors("the pistol")


## The camera stands beside the player: what is in its crosshair must be hit.
func _shoot_from_behind(away: float) -> void:
	_inv.add("ammo", 1)
	_player.first_person = false
	_player._apply_view()
	_player.camera_pivot.rotation.x = 0.0
	await _frames(40)
	var deer := await _meet("deer", away)
	await _hold_still(deer, away)
	_player.rotation.y = 0.0
	_player.camera_pivot.rotation.x = 0.0
	await _frames(3)
	deer.global_position = _player.camera.to_global(Vector3(0, 0, -away - 3.0)) - Vector3(0, 0.9, 0)
	await _frames(3)
	var full: float = deer.health
	await _press("attack")
	_check(deer.health < full, "third person hits the crosshair at %d m" % away)
	_player.first_person = true
	_player._apply_view()
	_world.wildlife.clear()
	await _frames(40)


## Every kind lives for a while with the player next to it.
func _test_animals() -> void:
	_player.choose(-1)
	for kind: String in load("res://scripts/core/creatures.gd").TYPES:
		var gun: bool = load("res://scripts/core/creatures.gd").TYPES[kind].get("shoots", false)
		var beast := await _meet(kind, 19.0 if gun else 9.0)  # a gun makes coming closer needless
		var start: Vector3 = beast.global_position
		beast.mind.provoke()
		await _frames(90)
		_check(is_instance_valid(beast) and beast.global_position.distance_to(start) > 1.0
				and beast.global_position.y > _terrain.height_at(beast.global_position.x, beast.global_position.z) - 0.6,
				"%s moves and stays on the ground" % kind)
	_world.wildlife.clear()
	_heal()
	_no_errors("all creatures")


func _test_mask() -> void:
	var brute := await _meet("brute", 8.0)
	brute.set_physics_process(false)
	brute.face(_player.global_position, 1.0)
	_check(brute.take_hit(40.0, _player.global_position, true) == 0.0, "an arrow bounces off the iron mask")
	_check(brute.take_hit(40.0, _ground(0, -20), true) > 0.0, "but not from behind")
	_no_errors("the brute")


func _test_attack() -> void:
	_inv.reset()
	var wolf := await _meet("wolf", 4.0)
	wolf.mind.provoke()
	for i in 360:
		await physics_frame
		if _player.health < 99.0:
			break
	_check(_player.health < 99.0, "a wolf bites (%.0f)" % _player.health)
	_world.wildlife.clear()
	_heal()
	_player.combat.take_hit(20.0, _ground(0, -3))
	var bare: float = 100.0 - _player.health
	_heal()
	_inv.add("shield")
	_inv.add("metal_armor")
	_inv.wear(_inv.bag().find("shield"))
	_inv.wear(_inv.bag().find("metal_armor"))
	_player.combat.take_hit(20.0, _ground(0, -3))
	_check(100.0 - _player.health < bare * 0.5, "armour and shield soften it (%.1f of %.1f)" % [100.0 - _player.health, bare])
	_heal()
	_no_errors("being bitten")


func _test_clothes() -> void:
	_inv.reset()
	for suit in ["cloth_suit", "leather_suit", "winter_coat", "metal_armor"]:
		_inv.add(suit)
		_inv.wear(_inv.bag().find(suit))
		await _frames(3)
		_check(_inv.worn["body"] == suit and not _inv.has(suit) and _player.visual.get_child_count() > 0, "%s is worn" % suit)
	_check(_inv.count("leather_suit") == 1, "the old clothes go back into the bag")
	_inv.take_off("body")
	_check(_inv.worn["body"] == "" and _inv.has("metal_armor"), "clothes can be taken off")
	await _press("inventory")
	await _frames(3)
	_check(_has_text(_world.menu, "ما ترتديه"), "the bag shows what is worn")
	await _press("inventory")
	_no_errors("the clothes")


func _test_cooking() -> void:
	_heal()
	_inv.reset()
	var fire: Node3D = _world.add_structure("Bonfire", _ground(0, -2), 0.0)
	fire.storage.add("raw_meat", 2)
	fire.interact()
	_check(_world.menu.mode == "storage", "a fire opens")
	fire.processor.tick(0.0)
	fire.processor.tick(30.0)
	await _frames(4)
	_check(fire.storage.count("cooked_meat") >= 1, "the meat is cooked")
	_world.menu.close()
	fire.free()
	for kind in ["Furnace", "Pot", "Rack", "Rain", "Farm", "Workbench", "Anvil", "Tower", "Bridge"]:
		var known: bool = load("res://scripts/core/fixtures.gd").item_of(kind) != ""
		if not known:
			_check(false, "%s is a fixture" % kind)
			continue
		var thing: Node3D = _world.add_structure(kind, _ground(0, -4), 0.0)
		await _frames(3)
		_check(thing.get_child_count() >= 2, "%s stands" % kind)
		thing.interact()
		await _frames(2)
		if _world.menu.mode != "":
			_world.menu.close()
		thing.free()
	_player.place_at(_ground(0, 0))
	_no_errors("the kitchen")


func _test_iron_tools() -> void:
	_inv.reset()
	var tree: Node
	var hard: Node
	for node in _world._live_nodes.values():
		if node.kind == 0 and node.hits_left == 5:
			tree = node
		if node.kind == node.Kind.HQM:
			hard = node
	_inv.add("iron_axe")
	_player.choose(0)
	_player._gather_from(tree)
	_check(_inv.count("wood") == 36, "the iron axe gives three times the wood (%d)" % _inv.count("wood"))
	_check(hard != null, "there is high quality metal")
	_player._gather_from(hard)
	_check(_inv.count("hqm") == 0, "an axe does not break it")
	_inv.add("iron_pickaxe")
	_player.choose(_inv.bag().find("iron_pickaxe"))
	_player._gather_from(hard)
	_check(_inv.count("hqm") > 0, "the iron pickaxe does")
	_no_errors("the iron tools")


func _test_fences() -> void:
	_inv.reset()
	_inv.add("palisade", 3)
	_player.equip(_inv.bag().find("palisade"))
	await _look_at(_ground(-14, 7), _ground(-14, 3))
	_check(_player.builder.place(), "a palisade stands (%s)" % _player.builder.reason)
	var first: Node3D = _world.structures().back()
	var wide: float = first.def["size"].x
	_player.equip(_inv.bag().find("palisade"))
	await _look_at(_ground(-14 - wide, 7), _ground(-14 - wide - 0.5, 3.4))
	_check(_player.builder.place(), "a second one (%s)" % _player.builder.reason)
	var second: Node3D = _world.structures().back()
	var gap := Vector2(second.position.x - first.position.x, second.position.z - first.position.z).length()
	_check(second != first and absf(gap - wide) < 0.05, "it joins the first (%.2f)" % gap)
	var gate: Node3D = _world.add_structure("Gate", _ground(-14, -4), 0.0)
	gate.interact()
	await _frames(30)
	_check(gate.is_open, "a gate opens")
	var spikes: Node3D = _world.add_structure("Spikes", _ground(10, 10), 0.0)
	var boar: Node3D = _world.wildlife.spawn("boar", _ground(10, 10))
	await _frames(90)
	_check(boar.health < boar.def["health"] and spikes.health < spikes.max_health, "spikes hurt")
	for node in [first, second, gate, spikes]:
		if is_instance_valid(node):
			node.free()
	_world.wildlife.clear()
	_player.builder.stop()
	_no_errors("fences")


func _test_raider_breaks_wall() -> void:
	_player.choose(-1)
	_player.place_at(_ground(30, 30))
	var wall: Node3D = _world.add_structure("Palisade", _ground(0, 0), 0.0)
	var full: float = wall.health
	var raider: Node3D = _world.wildlife.spawn("raider", _ground(0, 3))
	raider.mind.raid(wall)
	for i in 500:
		await physics_frame
		if not is_instance_valid(wall) or wall.health < full:
			break
	_check(not is_instance_valid(wall) or wall.health < full, "a raider breaks what was built")
	if is_instance_valid(wall):
		wall.free()
	# Somebody else breaks the wall while he lifts his arm.
	wall = _world.add_structure("Palisade", _ground(0, 0), 0.0)
	raider.mind.raid(wall)
	for i in 500:
		await physics_frame
		if raider.mind.mood == raider.mind.Mood.WARN:
			break
	_check(raider.mind.mood == raider.mind.Mood.WARN, "he is about to hit the next one")
	wall.free()
	await _frames(120)
	_check(raider.mind.mood != raider.mind.Mood.WARN, "and does not freeze when it is gone")
	_world.wildlife.clear()
	_player.place_at(_ground(0, 0))
	await _frames(10)
	_no_errors("the raid")


func _test_bed() -> void:
	_heal()
	var bed: Node3D = _world.add_structure("Bed", _ground(3, -3), 0.0)
	_world._time_of_day = 0.3
	bed.interact()
	_check(_player._spawn_pos.distance_to(bed.position) < 3.0, "a bed is the place to come back to")
	_world._time_of_day = 0.6
	var day: int = _world.day
	bed.interact()
	await _frames(400)
	_check(not _world.is_night() and _world.day == day + 1, "sleeping brings the morning")
	# The start is far away: dying brings the player to the bed, if it still stands.
	_player._start_pos = _ground(25, 25)
	_player.global_position = _ground(10, 10)
	_player.take_damage(999.0, true)
	_check(_player.global_position.distance_to(bed.position) < 3.0, "dying leads back to the bed")
	bed.free()
	_player.take_damage(999.0, true)
	_check(_player.global_position.distance_to(_ground(25, 25)) < 1.0, "but not to one that is gone")
	_player.place_at(_ground(0, 0))
	_no_errors("the bed")


func _test_sleep_and_raid() -> void:
	_heal()
	var rules: Script = load("res://scripts/core/build_rules.gd")
	var house := []
	for x in 4:
		house.append(_world.add_piece(rules.entry("foundation", Vector2i(x - 2, 5), 0, 0, _terrain.height_at(0, 15) + 0.3)))
	var bed: Node3D = _world.add_structure("Bed", _ground(3, -3), 0.0)
	_world.wildlife._raided = false
	_world.day = 3
	_world._time_of_day = 0.51
	bed.interact()
	_check(_world.is_night() and _world.day == 3, "the horn wakes the player on a raid night")
	_world.wildlife._watch_the_night()
	_check("raider" in _night_creatures(), "and the raiders are there")
	_world.wildlife.clear()
	await _frames(3)
	bed.interact()
	_check(_world._time_of_day > 0.9, "after the fight he can sleep on")
	_world._time_of_day = 0.3
	_world.day = 1
	_world.wildlife._watch_the_night()
	_world.wildlife.clear()
	for piece in house:
		_world.rules.remove(piece.entry["key"])
		piece.free()
	bed.free()
	_no_errors("the raid at night")


func _test_fire() -> void:
	_heal()
	_inv.reset()
	_player.place_at(_ground(0, 0))
	var fire: Node3D = _world.add_structure("Bonfire", _ground(2, 0), 0.0)
	_player.health = 20.0
	_player.hunger = 50.0
	await _frames(60)
	_check(_player.health > 20.5, "a fire heals (%.1f)" % _player.health)
	_player.hunger = 10.0
	_player.health = 20.0
	await _frames(60)
	_check(_player.health <= 20.0, "but not the hungry")
	fire.storage.add("raw_meat", 1)
	fire.fuel = 0.01
	await _frames(5)
	_check(not fire.is_lit() and _world.fire_near(_ground(2, 0), 2.0) == null, "without wood it goes out")
	await _frames(560)
	_check(fire.storage.count("cooked_meat") == 0, "and nothing gets cooked")
	_inv.add("wood", 30)
	_check("أشعلها" in fire.prompt(), "the prompt says what to do")
	fire.interact()
	await _frames(5)
	_check(fire.is_lit() and _inv.count("wood") == 10 and fire.storage.count("wood") == 19, "one press lights it again (%d)" % fire.storage.count("wood"))
	var saved: Dictionary = fire.save_data()
	fire.free()
	fire = _world.add_structure("Bonfire", _ground(2, 0), 0.0, saved)
	_check(absf(fire.fuel - saved["fuel"]) < 0.1, "a save keeps the fire")
	fire.free()
	_heal()
	_no_errors("the fire")


## Seconds inside the laboratory until the player is dead, and the way out.
func _test_sickness() -> void:
	_heal()
	_inv.reset()
	_player.place_at(_ground(0, 0))
	_player.radiation = 50.0
	await _frames(600)
	_check(_player.health > 60.0 and _player.radiation < 30.0, "a short visit can be survived (%.0f)" % _player.health)
	_heal()
	_player.radiation = 90.0
	_inv.add("syringe")
	_player._use_heal("syringe")
	_check(_player.radiation == 40.0, "the syringe helps against it")
	var lab: Node3D = _world.outposts["lab"]
	_heal()
	_player.radiation = 0.0
	_player.global_position = lab.to_global(Vector3(-4, 0.3, 2))
	var ticks := 0
	while _player.radiation > 0.0 or ticks < 5:
		await physics_frame
		ticks += 1
		if ticks > 2400:
			break
	_check(ticks > 900 and ticks < 2000, "without the suit the laboratory kills in half a minute (%d s)" % (ticks / 60))
	_world.wildlife.clear()
	for node in _world.structures():
		if node.get_meta("structure") == "Bag":
			node.free()
	_heal()
	await _frames(5)
	_no_errors("the radiation")


## Difficulty and controls are in the settings, for this game and for new ones.
func _test_settings() -> void:
	var settings: Node = root.get_node("Settings")
	var before: String = settings.difficulty
	var file: String = settings.path
	settings.path = "user://test_settings_adventure.cfg"
	var menu: CanvasLayer = load("res://scripts/ui/settings_menu.gd").new()
	menu.world = _world
	_world.add_child(menu)
	_click_text(menu, "سهل")
	_check(_world.difficulty == "easy" and settings.difficulty == before, "the difficulty of the running game changes")
	menu.world = null
	_click_text(menu, "صعب")
	_check(settings.difficulty == "hard" and _world.difficulty == "easy", "in the main menu it is for new games")
	settings.difficulty = before
	settings.load_file()
	_check(settings.difficulty == "hard", "and it is remembered")
	_click_text(menu, "خصّص تحكمك")
	_check(menu.find_children("*", "CanvasLayer", true, false).size() == 1, "the controls open from the settings")
	menu.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.path))
	settings.path = file
	settings.difficulty = before
	_world.difficulty = "normal"
	_no_errors("the settings")


func _click_text(menu: Node, text: String) -> void:
	for button: Button in menu.find_children("*", "Button", true, false):
		var words: Array = [button.text] + button.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
		if text in words and not button.is_queued_for_deletion():
			button.pressed.emit()
			return


## Far trees are drawn together and near ones are not.
func _test_scenery() -> void:
	_player.place_at(_ground(0, 0))
	_world.scenery._wait = 0.0
	await _frames(5)
	var far := 0
	for crowd in _world.scenery.get_children():
		far += crowd.multimesh.instance_count
	var hidden := 0
	var wrong := 0
	for node in _world._live_nodes.values():
		var mesh: Node3D = node.mesh_root.get_child(0)
		hidden += int(not mesh.visible)
		wrong += int(mesh.visible and node.position.distance_to(_player.camera.global_position) > 100.0)
	_check(far > 50 and far == hidden and wrong == 0, "every far tree is drawn once (%d, %d)" % [far, hidden])
	_no_errors("the far view")


func _test_bag_at_death() -> void:
	_heal()
	_world._time_of_day = 0.3
	_inv.reset()
	_inv.add("stone_hatchet")
	_inv.add("wood", 80)
	_inv.move_slot(_inv.bag(), _inv.bag().find("wood"), _inv.bag(), 10)
	_player.place_at(_ground(0, 0))
	_player.global_position = _ground(20, 20)
	await _frames(5)
	_player.take_damage(999.0, true)
	await _frames(10)
	_check(_inv.has("stone_hatchet") and not _inv.has("wood"), "the belt is kept, the rest is lost")
	var lost: Node3D
	for node in _world.structures():
		if node.get_meta("structure") == "Bag":
			lost = node
	_check(lost != null and lost.position.distance_to(_ground(20, 20)) < 3.0, "a bag lies where the player died")
	if lost:
		lost.interact()
		await _frames(2)
		_check(_inv.count("wood") == 80, "and gives everything back")
	_world.difficulty = "easy"
	_inv.move_slot(_inv.bag(), _inv.bag().find("wood"), _inv.bag(), 10)
	_player.take_damage(999.0, true)
	await _frames(10)
	_check(_inv.count("wood") == 80, "an easy game keeps the bag")
	_world.difficulty = "normal"
	_no_errors("dying")


func _test_wear() -> void:
	_heal()
	_inv.reset()
	_inv.add("stone_hatchet")
	_player.choose(0)
	var tree: Node
	for node in _world._live_nodes.values():
		if node.kind == 0 and node.hits_left == 5:
			tree = node
	_player._gather_from(tree)
	_check(_inv.bag().at(0).get("wear") == 1, "gathering wears the hatchet")
	_inv.bag().at(0)["wear"] = 75
	_inv.add("wood", 200)
	_inv.add("stone", 100)
	var cost: Dictionary = _inv.repair_cost(0)
	_world.menu.open("bag")
	_world.menu.slot_clicked(_inv.bag(), 0)
	_check(_has_text(_world.menu, "50") and cost["wood"] == 30, "the bag shows how worn it is")
	_world.menu.close()
	var wood: int = _inv.count("wood")
	_check(_inv.repair(0) and not _inv.bag().at(0).has("wear") and _inv.count("wood") == wood - 30, "it can be repaired")
	_inv.bag().at(0)["wear"] = 149
	_said.clear()
	_player._gather_from(tree)
	_check(not _inv.has("stone_hatchet") and "انكسر" in " ".join(_said), "at last it breaks")
	_check(_player.hand() == "", "and the hand is empty")
	_inv.add("spear")
	_inv.bag().at(0)["wear"] = 9
	_inv.move_slot(_inv.bag(), 0, _inv.bag(), 12)
	_player.global_position = _ground(20, 20)
	_player.take_damage(999.0, true)
	await _frames(5)
	for node in _world.structures():
		if node.get_meta("structure") == "Bag":
			node.interact()
	_check(_inv.bag().at(_inv.bag().find("spear")).get("wear") == 9, "a lost and found spear is as worn as before")
	_no_errors("wear")


func _test_guard() -> void:
	_inv.reset()
	_player.choose(-1)
	var guard := await _meet("scientist", 9.0)
	guard.mind.provoke()
	for i in 300:
		await physics_frame
		if _player.health < 99.0:
			break
	_check(_player.health < 99.0 and guard.global_position.distance_to(_player.global_position) > 6.0, "a guard shoots from a distance")
	var wall: Node3D = _world.add_structure("Palisade", _ground(0, -1.6), 0.0)
	await _frames(90)
	_heal()
	guard.mind._look = 99.0
	_check(not guard.mind._can_reach(_player), "but not through a wall")
	wall.free()
	_world.wildlife.clear()
	_heal()
	_no_errors("the guard")


## The whole chain: card, fuse, depot, suit, laboratory.
func _test_outposts() -> void:
	_heal()
	_inv.reset()
	var station: Node3D = _world.outposts["station"]
	var depot: Node3D = _world.outposts["depot"]
	var lab: Node3D = _world.outposts["lab"]
	_check(_player.hand() == "", "nothing is in the hand")
	await _loot(station.crates[0])
	_check(_inv.has("green_card") and _inv.has("fuse"), "the station has a card and a fuse")
	_check(not station.crates[0].visible, "the empty crate is gone")
	# Walking through the entrance and up to the locked door.
	_player.global_position = depot.to_global(Vector3(-1.7, 0.4, -8.0))
	_player.rotation.y = depot.rotation.y + PI
	await _frames(10)
	Input.action_press("move_forward")
	await _frames(70)
	Input.action_release("move_forward")
	_check(depot.to_local(_player.global_position).z > -4.0, "one can walk into the depot (%.1f)" % depot.to_local(_player.global_position).z)
	var before_door: Vector3 = depot.door.to_global(Vector3(0, 0.1, -1.6))
	await _look_at(before_door, depot.door.to_global(Vector3(0, 1.2, 0)))
	_check(_player.builder.target() == depot.door and "الفيوز" in depot.door.prompt(), "the door asks for a fuse")
	await _press("interact")
	await _press("interact")
	_check(depot.door.is_open() and not _inv.has("green_card") and not _inv.has("fuse"), "fuse and card open it")
	await _frames(60)
	_player.rotation.y = depot.rotation.y + PI
	Input.action_press("move_forward")
	await _frames(50)
	Input.action_release("move_forward")
	_check(depot.to_local(_player.global_position).z > 1.5, "and one can walk through (%.1f)" % depot.to_local(_player.global_position).z)
	var behind: Vector3 = _world.reachable(_player.global_position)
	_check(depot.door.to_local(behind).z < -1.0 and depot.door.to_local(behind).z > -2.5, "who dies in there finds the bag in front of the door")
	_check(_world.reachable(_ground(0, 0)) == _ground(0, 0), "and everywhere else where he fell")
	await _loot(depot.crates[0])
	_check(_inv.has("blue_card") and _inv.has("hazmat_suit"), "the depot has the blue card and the suit")
	_player.global_position = lab.door.to_global(Vector3(0, 0.1, -1.6))
	_player.radiation = 0.0
	await _frames(60)
	_check(_player.radiation > 3.0 and "إشعاع" in _hud._radiation.text, "the laboratory is poisoned (%.1f)" % _player.radiation)
	_inv.wear(_inv.bag().find("hazmat_suit"))
	var dose: float = _player.radiation
	await _frames(60)
	_check(_player.radiation < dose, "the suit keeps it out")
	lab.door.interact()
	lab.door.interact()
	_check(lab.door.is_open(), "the blue card opens the laboratory")
	await _loot(lab.crates[0])
	_check(_inv.has("pistol") and _inv.has("ammo"), "a pistol lies there")
	lab.door.open_left = 0.01
	await _frames(5)
	_check(not lab.door.is_open(), "the door closes again")
	_player.global_position = lab.door.to_global(Vector3(0, 0.1, 2.0))
	lab.door.interact()
	_check(lab.door.is_open(), "nobody is locked in")
	_check(_world.blocked_reason(Vector2i(roundi(52 / 3.0), roundi(70 / 3.0))) != "", "no house can stand on the depot")
	_inv.take_off("body")
	_player.radiation = 0.0
	_player.place_at(_ground(0, 0))
	await _frames(5)
	_no_errors("the outposts")


## Opens a crate and takes everything with clicks.
func _loot(crate: Node3D) -> void:
	_player.global_position = crate.to_global(Vector3(0, 0.1, 1.4))
	await _frames(3)
	crate.interact()
	for item in crate.storage.to_array():
		_world.menu.slot_clicked(crate.storage, item["slot"])
	_world.menu.close()
	await _frames(3)


func _player_of(world: Node) -> Node:
	return world.get_node("Player")


func _test_rotten_food() -> void:
	_heal()
	_inv.reset()
	_inv.add("raw_meat", 2)
	_check(not _inv.is_spoiled(_inv.bag().find("raw_meat")), "fresh meat is good")
	_inv.age(100000.0)
	_check(_inv.is_spoiled(_inv.bag().find("raw_meat")), "old meat rots")
	_inv.add("jerky")
	_inv.age(100000.0)
	_check(not _inv.is_spoiled(_inv.bag().find("jerky")), "jerky does not")
	_no_errors("rotten food")


func _test_night_pack() -> void:
	_world.wildlife.clear()
	_world.day = 4
	_world._time_of_day = 0.3
	_world.wildlife.enabled = true
	await _frames(40)
	_world._time_of_day = 0.56
	await _frames(60)
	var pack := 0
	for c in get_nodes_in_group("creature"):
		pack += int(c.has_meta("night"))
	_check(pack > 0, "wolves come at night (%d)" % pack)
	_check(_world.wildlife.living() <= 24, "but not too many live at once (%d)" % _world.wildlife.living())
	_world._time_of_day = 0.3
	await _frames(40)
	_world.wildlife.enabled = false
	_world.wildlife.clear()
	_heal()
	_no_errors("the night")


func _test_weather() -> void:
	_player.place_at(_ground(0, 0))
	_world.weather.change_to("rain", 60.0)
	await _frames(20)
	_check(_world.weather.raining and _world.weather.wets(_player), "it rains on the player")
	for id in ["fog", "clear"]:
		_world.weather.change_to(id, 60.0)
		await _frames(5)
	_check(not _world.weather.raining, "and stops")
	_no_errors("the weather")


func _test_map() -> void:
	_inv.reset()
	await _press("open_map")
	var map: Node
	for child in _world.get_children():
		if child.get_script() == load("res://scripts/ui/map_screen.gd"):
			map = child
	_check(map != null and not map.is_open, "no map without a map")
	_inv.add("map")
	_inv.add("compass")
	await _press("open_map")
	_check(map.is_open and _has_text(map, "المنجم"), "the map shows the mine")
	await _press("open_map")
	await _frames(2)
	_check(not map.is_open and map._compass.visible, "the compass stays")
	_no_errors("the map")


func _test_trader() -> void:
	_inv.reset()
	_inv.add("scrap", 50)
	_inv.add("leather", 50)
	_inv.add("wood", 500)
	_inv.add("raw_meat", 20)
	var journal: RefCounted = _world.story.journal
	_world.get_node("Trader").interact()
	await _frames(3)
	var menu: Node = _world.get_child(-1)
	_check(_player.input_locked and menu.has_method("_on_deal"), "the trader talks")
	var deal := -1
	for i in load("res://scripts/core/trade.gd").DEALS.size():
		if load("res://scripts/core/trade.gd").can(load("res://scripts/core/trade.gd").DEALS[i], _inv.bag()):
			deal = i
			break
	_check(deal >= 0, "there is something to buy")
	var give: String = load("res://scripts/core/trade.gd").DEALS[deal][0].keys()[0]
	var had: int = _inv.count(give)
	menu._on_deal(deal)
	_check(_inv.count(give) < had, "the price is paid")
	menu._on_take()
	_check(journal.job_taken, "a job is taken")
	journal.record(journal.current_job()["deed"], journal.current_job()["need"])
	menu._on_reward()
	_check(journal.job == 1, "and paid")
	menu.close()
	await _frames(3)
	_check(not _player.input_locked, "one can leave")
	_no_errors("the trader")


func _test_story() -> void:
	var tower: Node3D
	for child in _world.get_children():
		if child.get_script() == load("res://scripts/world/radio_tower.gd"):
			tower = child
	tower.interact()
	_check(not _world.story.journal.won, "a broken tower does not call")
	var parts := 0
	for child in _world.get_children():
		if child.get_script() == load("res://scripts/world/radio_part.gd"):
			child.interact()
			parts += 1
	_check(parts == 2 and _world.story.journal.parts.size() == 2, "two parts lie on the island")
	var brute: Node3D = _world.wildlife.spawn("brute", _ground(0, -5))
	brute.take_hit(9999.0, _ground(0, 0))
	await _frames(3)
	brute.interact()
	_check(_world.story.journal.has_all_parts(), "the brute has the third")
	tower.interact()
	_check(_world.story.journal.won and paused, "the tower calls for help")
	var ending: Node = _world.get_child(-1)
	ending._stay()
	await _frames(5)
	_check(not paused and not is_instance_valid(ending), "one can stay on the island")
	_no_errors("the story")


## Things that lie on the ground, of one kind.
func _lying(id: String) -> Array:
	return _world.get_children().filter(func(n: Node) -> bool:
		return "item_id" in n and n.item_id == id and not n.is_queued_for_deletion())


func _find_button(node: Node, text: String) -> Button:
	if node is Button and node.text == text and not node.is_queued_for_deletion():
		return node
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null and not child.is_queued_for_deletion():
			return found
	return null


func _times_said(word: String) -> int:
	return Array(_said).filter(func(text: String) -> bool: return word in text).size()


## Opens the bag, clicks the slot of this item and throws it away.
func _throw_away(id: String) -> bool:
	_world.menu.open("bag")
	_world.menu.slot_clicked(_inv.bag(), _inv.bag().find(id))
	await _frames(3)
	var button := _find_button(_world.menu, "ارمِه")
	var found := button != null  # the button is gone after the press
	if found:
		button.pressed.emit()
		await _frames(3)
	_world.menu.close()
	await _frames(3)
	return found


func _test_full_bag() -> void:
	_heal()
	_inv.reset()
	for i in _inv.capacity:
		_inv.add("spear")
	_player.place_at(_ground(-8, 8))
	await _frames(5)
	_said.clear()
	var food: Node3D = load("res://scenes/world/pickup.tscn").instantiate()
	food.item_id = "food"
	food.position = _ground(-8, 8)
	_world.add_child(food)
	await _frames(60)
	_check(_times_said("ممتلئة") == 1, "a full bag says so once (%d)" % _times_said("ممتلئة"))
	_player.place_at(_ground(-8, 14))
	await _frames(5)
	_player.place_at(_ground(-8, 8))
	await _frames(30)
	_check(_times_said("ممتلئة") == 2, "and once more on coming back (%d)" % _times_said("ممتلئة"))
	_inv.consume("spear")
	await _frames(10)
	_check(not is_instance_valid(food) and _inv.has("food"), "with room it is taken")
	_player.place_at(_ground(0, 0))
	_no_errors("the full bag")


func _test_drop() -> void:
	_heal()
	_inv.reset()
	_inv.add("stone_hatchet")
	_inv.bag().at(0)["wear"] = 20
	_player.place_at(_ground(-8, -8))
	await _frames(5)
	_check(await _throw_away("stone_hatchet"), "the bag has a button to throw a thing away")
	_check(not _inv.has("stone_hatchet") and _lying("stone_hatchet").size() == 1, "it lies on the ground")
	await _frames(30)
	_check(not _inv.has("stone_hatchet"), "and is not taken back at once")
	_player.place_at(_ground(-8, -14))
	await _frames(5)
	for thing: Node3D in _lying("stone_hatchet"):
		_player.place_at(thing.position)
	await _frames(10)
	var slot: int = _inv.bag().find("stone_hatchet")
	_check(slot >= 0 and _inv.bag().at(slot).get("wear") == 20, "walking back takes it, as worn as before")
	_inv.reset()
	_inv.add("raw_meat", 4)
	_inv.age(100000.0)
	await _throw_away("raw_meat")
	_player.place_at(_ground(-8, -14))
	await _frames(5)
	for thing: Node3D in _lying("raw_meat"):
		_player.place_at(thing.position)
	await _frames(10)
	slot = _inv.bag().find("raw_meat")
	_check(slot >= 0 and _inv.count("raw_meat") == 4 and _inv.is_spoiled(slot), "throwing meat away does not make it fresh")
	_player.place_at(_ground(0, 0))
	_no_errors("throwing away")


## The first cell from here where a foundation may stand.
func _free_cell() -> Vector2i:
	for x in range(-6, 7):
		for z in range(-6, 7):
			if _world.blocked_reason(Vector2i(x, z)) == "":
				return Vector2i(x, z)
	return Vector2i.ZERO


func _test_built_over() -> void:
	_player.place_at(_ground(-20, -20))
	await _frames(5)
	var cell := _free_cell()
	var at := Vector2(cell) * 3.0
	for kind in ["Box", "Bag"]:
		var thing: Node3D = _world.add_structure(kind, _ground(at.x, at.y), 0.0)
		await _frames(3)
		_check(_world.blocked_reason(cell) != "", "no foundation over a %s" % kind)
		thing.free()
		await _frames(3)
	var fence: Node3D = _world.add_structure("Palisade", _ground(at.x, at.y + 1.5), 0.0)
	await _frames(3)
	_check(_world.blocked_reason(cell) == "", "a fence along the edge is no hindrance")
	fence.free()
	_player.place_at(_ground(0, 0))
	_no_errors("building over things")


## What the builder says when the player looks at this spot with a box in hand.
func _box_at(x: float, z: float) -> String:
	await _look_at(_ground(x, z + 3.0), Vector3(x, _terrain.height_at(x, z), z))
	_player.builder._update_plan()
	return _player.builder.reason if not _player.builder.plan.is_empty() else "no plan"


func _test_placing_limits() -> void:
	_heal()
	_world.wildlife.clear()
	_inv.reset()
	_inv.add("wooden_box")
	_player.take_in_hand("wooden_box")
	var said: String = await _box_at(0, -6)
	_check(said == "", "a box on open ground (%s)" % said)
	var road: float = load("res://scripts/world/terrain.gd").ROAD_RADIUS
	said = await _box_at(road, 0)
	_check("الشارع" in said, "not on the road (%s)" % said)
	var lab: Vector3 = _world.outposts["lab"].global_position
	said = await _box_at(lab.x, lab.z + 11.0)
	_check("محجوز" in said, "not at the laboratory (%s)" % said)
	var other: Node3D = _world.add_structure("Box", _ground(0, -6), 0.0)
	await _frames(3)
	said = await _box_at(0.9, -6)
	_check("مشغول" in said, "not into another box (%s)" % said)
	other.free()
	_player.choose(-1)
	_player.place_at(_ground(0, 0))
	await _frames(5)
	_no_errors("placing things")


func _night_creatures() -> Array:
	var out := get_nodes_in_group("creature").filter(func(c: Node) -> bool: return c.has_meta("night") and not c.is_queued_for_deletion()).map(func(c: Node) -> String: return c.kind)
	out.sort()
	return out


func _test_save() -> void:
	_inv.reset()
	_inv.add("leather_suit")
	_inv.wear(_inv.bag().find("leather_suit"))
	_inv.add("raw_meat", 3)
	_inv.age(100000.0)
	_inv.add("spear")
	_inv.bag().at(_inv.bag().find("spear"))["wear"] = 11
	_world.look = {"woman": true, "skin": 2, "hair": 1, "beard": false}
	_world.outposts["lab"].crates[0].storage.load_array([])
	_world.outposts["depot"].door.load_data({"powered": true, "open_left": 120.0})
	_world.outposts["lab"].door.load_data({"powered": true})
	for x in 4:
		_world.add_piece(load("res://scripts/core/build_rules.gd").entry("foundation", Vector2i(x - 2, 6), 0, 0, _terrain.height_at(0, 20) + 0.3))
	_world.wildlife.clear()
	_world.day = 3
	_world._time_of_day = 0.6
	await _frames(3)
	_world.wildlife._was_night = false
	_world.wildlife._watch_the_night()
	_world.wildlife._watch_the_night()
	var pack := _night_creatures()
	_check("raider" in pack and "wolf" in pack, "a raid is going on %s" % [pack])
	var gate: Node3D = _world.add_structure("Gate", _ground(-14, -4), 0.5)
	gate.take_damage(30.0)
	gate.interact()
	var left: float = gate.health
	# An arrow that landed and a tool that was thrown away lie on the ground.
	_player.place_at(_ground(16, 16))
	for i in 30:
		if not _lying("arrow").is_empty():
			break
		var arrow: Node3D = load("res://scripts/world/arrow.gd").new()
		arrow.shooter = _player
		arrow.velocity = Vector3(0, -20, 0)
		arrow.position = _ground(8, 8) + Vector3(0, 2, 0)
		_world.add_child(arrow)
		await _frames(15)
	_inv.add("stone_pickaxe")
	_inv.bag().at(_inv.bag().find("stone_pickaxe"))["wear"] = 7
	await _throw_away("stone_pickaxe")
	_world.weather.change_to("rain", 100.0)
	_world.difficulty = "hard"
	_check(_world.save_game(), "the game can be saved")
	_world.free()
	_inv.reset()
	load("res://scripts/world/world.gd").continue_saved = true
	_world = load("res://scenes/world/world.tscn").instantiate()
	_world.save_key = KEY
	root.add_child(_world)
	await _frames(3)
	_world.wildlife._watch_the_night()
	_check(_night_creatures() == pack, "loading does not send the raid again %s" % [_night_creatures()])
	var doors: Array = ["depot", "lab"].map(func(kind: String) -> Node: return _world.outposts[kind].door)
	_check(doors[0].is_open() and doors[0].open_left > 110.0, "the opened door is still open")
	_check(doors[1].powered and not doors[1].is_open(), "the fuse is still in the other one")
	_check(_inv.worn["body"] == "leather_suit", "the clothes are back")
	_check(_inv.bag().at(_inv.bag().find("spear")).get("wear") == 11, "the spear is as worn as before")
	_check(_world.look["woman"] and _player_of(_world).visual.look["skin"] == 2, "the player looks the same")
	_check(_world.outposts["lab"].crates[0].left > 800.0 and not _world.outposts["depot"].crates[1].storage.items.is_empty(), "the looted crate is still gone")
	_check(_inv.is_spoiled(_inv.bag().find("raw_meat")), "the rotten meat is still rotten")
	_check(_world.story.journal.won and _world.story.journal.job == 1, "the story is back")
	_check(_world.weather.raining and _world.difficulty == "hard", "the rain and the difficulty too")
	_check(_lying("arrow").size() == 1, "the arrow still lies there")
	var pickaxes := _lying("stone_pickaxe")
	_check(pickaxes.size() == 1 and pickaxes[0].get("wear") == 7, "and the thrown pickaxe, as worn as before")
	var back: Node3D
	for node in _world.structures():
		if node.get_meta("structure") == "Gate":
			back = node
	_check(back != null and back.is_open and absf(back.health - left) < 0.1, "the gate is open and damaged")
	load("res://scripts/world/world.gd").continue_saved = false
	_world.free()
	SaveSystem.erase(KEY)
	_no_errors("saving the adventure")
