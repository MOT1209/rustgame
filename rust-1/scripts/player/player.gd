extends CharacterBody3D
## Player controller (Phases 1-7).
## Movement, jump, sprint, first/third-person camera (V), building,
## gathering, survival stats (health/hunger), consumables, axe + torch.

const WALK_SPEED := 4.5
const RUN_SPEED := 8.0
const JUMP_VELOCITY := 6.0
const MOUSE_SENSITIVITY := 0.0025
const PITCH_LIMIT := 1.48353  # 85 degrees in radians

const INTERACT_MASK := 5  # world (1) + building (4)
const INTERACT_RANGE := 3.6  # from the eyes
const HIT_COOLDOWN := 0.45
const EYE_HEIGHT := 1.66
const THIRD_PERSON_OFFSET := Vector3(0.65, 0.35, 3.8)
const SWIM_DEPTH := 1.15  # the feet hang this far below the sea level (y = 0)
const MAP_RADIUS := 168.0
const WORLD_FLOOR := -50.0  # below this the player has left the map

const STEP_HEIGHT := 0.62  # walks up onto foundations without jumping
const Builder := preload("res://scripts/player/builder.gd")

const MAX_HEALTH := 100.0
const MAX_HUNGER := 100.0
const COMFORT_HEAL := 1.5

# The verified survival system (port of js/player/survival.ts). The player's
# own numbers below stay as they are, but the tick now also drives thirst,
# stamina, temperature and radiation with the same rules as the JS game.
const Survival := preload("res://scripts/core/survival.gd")
const Stamina := preload("res://scripts/core/stamina.gd")
const Damage := preload("res://scripts/core/damage.gd")
const Items := preload("res://scripts/core/items.gd")
const Config := preload("res://scripts/core/config.gd")
const Arrow := preload("res://scripts/world/arrow.gd")

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var visual: Node3D = $Visual

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var builder: Builder
## True while a menu is open: the player stands still.
var input_locked := false
## The phone's stick: x to the right, y back, length up to 1.
var stick := Vector2.ZERO
var _attacking := false

var health := MAX_HEALTH
var hunger := MAX_HUNGER
var thirst := 100.0
var stamina := 100.0
var temperature := 100.0
var radiation := 0.0
var bleeding := 0.0

var first_person := true
var look: Dictionary = {}
var _hands: Node3D
var _arm: MeshInstance3D
var _worn_before := "?"
## The chosen belt slot, -1 = bare hands.
var belt_slot := 0
var _slot_before := -1
var _hand := ""  # the item the hand was last set up for
var _told_about_tools := false
var _held := ""
var _held_node: Node3D
var _hit_wait := 0.0
var _bob := 0.0
var _landing := 0.0
var _shake := 0.0
var _hand_swing := 0.0
var _spawn_pos := Vector3.ZERO
var _was_on_floor := true
var _fall_speed := 0.0
var _last_health_int := -1
var _last_hunger_int := -1
var _is_sprinting := false
var _sprint_locked := false  # exhausted: release Shift before sprinting again
var _is_night := false
var crouching := false
var has_bed := false
var _geiger := 0.0
var _step_at := 0.0
var _pull := -1.0  # how long the bow is drawn, -1 = not
var _was_freezing := false
var _torch_light: OmniLight3D

func _ready() -> void:
	add_to_group("player")
	_spawn_pos = global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	floor_max_angle = deg_to_rad(50.0)  # the stairs rise at 45
	floor_snap_length = 0.4
	builder = Builder.new()
	add_child(builder)
	_setup_torch()
	_setup_hands()
	_apply_view()
	_push_stats(true)
	Inventory.changed.connect(sync_hand)
	Inventory.changed.connect(_show_clothes)
	sync_hand(true)

func _setup_torch() -> void:
	_torch_light = OmniLight3D.new()
	_torch_light.name = "TorchLight"
	_torch_light.position = Vector3(0.3, 1.7, 0.3)
	_torch_light.light_color = Color(1.0, 0.75, 0.45)
	_torch_light.light_energy = 0.0
	_torch_light.omni_range = 9.0
	_torch_light.shadow_enabled = false
	visual.add_child(_torch_light)

func set_torch_lit(lit: bool) -> void:
	if _torch_light:
		_torch_light.light_energy = 2.4 if lit and Inventory.has("torch") else 0.0
		_torch_light.visible = _torch_light.light_energy > 0.0

## The world tells the player when the cold part of the night is on.
func set_night(night: bool) -> void:
	if night and not _is_night:
		GameEvents.show_message("حلّ الليل. ابقَ قرب نار المخيم لتدفأ!")
	_is_night = night

## The arm and the hatchet seen in first person.
func _setup_hands() -> void:
	_hands = Node3D.new()
	_hands.name = "Hands"
	camera.add_child(_hands)
	var arm := GameModels.show(GameModels.forearm(), 0.006)
	_arm = arm
	arm.rotation = Vector3(0.35, 0.30, 0)
	_hands.add_child(arm)
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hold("")

# --- look and clothes ---

func set_look(data: Variant) -> void:
	look = visual.read_look(data)
	_worn_before = "?"
	_show_clothes()

func _show_clothes() -> void:
	var ids: Array = Inventory.wear.ids()
	if str(ids) == _worn_before:
		return
	_worn_before = str(ids)
	visual.dress(ids, "", look)
	_arm.mesh = GameModels.forearm(visual.SKINS[visual.look["skin"]], Clothes.sleeve(ids), Clothes.glove(ids))

# --- the belt and the hand ---

## The item in the chosen belt slot, "" = bare hands.
func hand() -> String:
	return Inventory.bag().at(belt_slot).get("id", "") if belt_slot >= 0 else ""

func choose(slot: int) -> void:
	belt_slot = slot
	GameEvents.notify_belt(slot)
	sync_hand(true)

## A number key or a touch: the same slot again puts the item away.
func press_slot(slot: int) -> void:
	choose(-1 if slot == belt_slot else slot)

## What is in the hand decides: the plan builds, a campfire can be placed.
func sync_hand(force := false) -> void:
	var id := hand()
	if id == _hand and not force:
		return
	_hand = id
	hold(id)
	if input_locked:
		return  # closing the menu calls this again
	if id == "building_plan":
		builder.start(builder.selected if builder.selected in Builder.BAR else "foundation")
	elif Builder.FREE.has(id):
		builder.start(id, true)
	elif builder.active:
		builder.stop()

## Takes an item from anywhere in the bag. False when there is none.
func take_in_hand(id: String) -> bool:
	var slot := Inventory.bag().find(id)
	if slot >= 0:
		equip(slot)
	return slot >= 0

func equip(slot: int) -> void:
	if slot >= Inventory.BELT:
		var to := Inventory.bag().free_slot(0, Inventory.BELT)
		if to < 0:
			to = maxi(belt_slot, 0)
		Inventory.move_slot(Inventory.bag(), slot, Inventory.bag(), to)
		slot = to
	if slot != belt_slot:
		_slot_before = belt_slot
		choose(slot)

## The plan comes into the hand, and the same key puts it away again.
func _toggle_plan() -> void:
	if hand() == "building_plan":
		choose(_slot_before if _slot_before != belt_slot else -1)
	elif not take_in_hand("building_plan"):
		GameEvents.show_message("اضغط %s واصنع مخطط بناء أولًا — 20 خشب" % Controls.hint("craft_menu"))

## True for what is eaten, drunk or put on a wound.
static func is_usable(id: String) -> bool:
	return id == "syringe" or not Items.get_food_def(id).is_empty()

## Uses what is in the hand. False when it is something to hit with.
func _use_hand() -> bool:
	var id := hand()
	var target := builder.target()
	if id == "bow":
		if Inventory.has("arrow"):
			_pull = 0.0
			Sfx.play("draw")
		else:
			GameEvents.show_message("تحتاج سهامًا. اصنعها من الخشب والحجر")
		return true
	if id == "pistol":
		_shoot()
		return true
	if id == "hammer" and target != null and target.has_method("set_tier"):
		builder.upgrade()
		return true
	if not is_usable(id):
		return false
	if _hit_wait <= 0.0:
		_hit_wait = HIT_COOLDOWN
		swing()
		if not _is_full(id):
			use_item(id)
	return true

## Nobody should waste food. Says so and returns true.
func _is_full(id: String) -> bool:
	var def := Items.get_food_def(id)
	var feeds: bool = def.get("hungerRestore", 0) > 0 and hunger < MAX_HUNGER - 1.0
	var drinks: bool = def.get("thirstRestore", 0) > 0 and thirst < Config.MAX_THIRST - 1.0
	if id in ["syringe", "bandage"] or feeds or drinks:
		return false
	GameEvents.show_message("لست عطشان" if id == "water" else "لست جائعًا")
	return true

## Shows an item in the hand; "" is the stone everybody starts with.
func hold(item: String) -> void:
	if _held_node != null and item == _held:
		return
	_held = item
	if _held_node:
		_held_node.queue_free()
	_held_node = ItemModels.node(item if not item.is_empty() else "stone")
	match item:
		"":
			_held_node.scale = Vector3.ONE * 0.085
			_held_node.position = Vector3(-0.01, 0.03, -0.05)
		"building_plan":
			_held_node.scale = Vector3.ONE * 0.24
			_held_node.position = Vector3(-0.05, 0.07, -0.08)
			_held_node.rotation = Vector3(1.0, 0.25, 0)
		"stone_hatchet", "stone_pickaxe", "metal_hatchet", "metal_pickaxe", "hammer", "spear", "bow", "pistol":
			_held_node.rotation = Vector3(-0.42, 0.10, 0.12)
			_held_node.position = Vector3(-0.01, 0.09, -0.04)
			_held_node.scale = Vector3.ONE * 0.8
		_:
			# The models come in very different sizes.
			var box := ItemIcons._bounds(_held_node, Transform3D.IDENTITY)
			var size := (0.55 if item in ["torch", "machete"] else 0.20) / maxf(box.get_longest_axis_size(), 0.001)
			var holder := Node3D.new()
			holder.add_child(_held_node)
			_held_node.position = -box.get_center()
			holder.scale = Vector3.ONE * size
			holder.position = Vector3(-0.02, 0.20 if size * box.size.y > 0.3 else 0.10, -0.06)
			holder.rotation = Vector3(-0.25, 0.5, 0.08)
			_held_node = holder
	_hands.add_child(_held_node)
	visual.show_tool(item)
	for part: MeshInstance3D in _held_node.find_children("*", "MeshInstance3D", true, false) + ([_held_node] if _held_node is MeshInstance3D else []):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func held_item() -> String:
	return _held if not _held.is_empty() else "stone"

func swing() -> void:
	_hand_swing = 1.0
	visual.chop()

func can_afford(cost: Dictionary) -> bool:
	for item in cost:
		if not Inventory.has(item, cost[item]):
			return false
	return true

func _apply_view() -> void:
	visual.visible = not first_person
	_hands.visible = first_person

## Puts the player somewhere and makes it the respawn point.
func place_at(pos: Vector3) -> void:
	global_position = pos
	_spawn_pos = pos
	velocity = Vector3.ZERO

func _look(event: InputEventMouseMotion) -> void:
	turn_view(event.relative * MOUSE_SENSITIVITY * Controls.mouse_speed)

## Turns the head: x to the right, y down, in radians.
func turn_view(by: Vector2) -> void:
	rotate_y(-by.x)
	camera_pivot.rotate_x(-by.y)
	camera_pivot.rotation.x = clampf(camera_pivot.rotation.x, -PITCH_LIMIT, PITCH_LIMIT)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_released("attack"):
		_attacking = false
		_release_bow()
	# A finger also sends mouse events; TouchControls already handles it.
	if input_locked or (event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION):
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if builder.wheel.visible:
			builder.wheel.push(event.relative)
		else:
			_look(event)
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			choose(posmod(belt_slot + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), Inventory.BELT))
		return
	for i in Inventory.BELT:
		if event.is_action_pressed("belt_%d" % (i + 1)):
			press_slot(i)
			return
	var click := event.is_action_pressed("attack")
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("crouch"):
		crouching = not crouching
	elif event.is_action_pressed("toggle_camera"):
		first_person = not first_person
		_apply_view()
	elif event.is_action_pressed("build_open"):
		_toggle_plan()
	elif builder.active:
		_build_input(event, click)
	elif click:
		if not _use_hand():
			_attacking = true
			_hit()
	elif event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("turn_piece"):
		builder.turn_target()
	elif event.is_action_pressed("upgrade_build"):
		builder.upgrade()
	elif event.is_action_pressed("demolish"):
		builder.demolish()
	elif event.is_action_pressed("heal"):
		_use_heal()
	elif event.is_action_pressed("eat_food"):
		_eat_food()
	elif event.is_action_pressed("drink_water"):
		_drink_water()

func _build_input(event: InputEvent, click: bool) -> void:
	if click:
		builder.place()
	elif event.is_action_pressed("turn_piece"):
		builder.turn()
	elif event.is_action_pressed("interact"):
		builder.open_wheel()
	elif event.is_action_released("interact"):
		builder.close_wheel()

func _process(delta: float) -> void:
	_tick_survival(delta)

func _physics_process(delta: float) -> void:
	_apply_gravity(delta)
	_handle_jump()
	_handle_movement(delta)
	_track_fall()
	_step_up(delta)
	move_and_slide()
	_apply_fall_damage()
	if global_position.y < WORLD_FLOOR:
		_die()
	_keep_on_map()
	_face_movement_direction()
	visual.animate(Vector2(velocity.x, velocity.z).length(), is_on_floor(), delta, crouching, is_swimming())
	camera_pivot.position.y = move_toward(camera_pivot.position.y, 1.08 if crouching else EYE_HEIGHT, delta * 4.0)
	_move_camera(delta)
	_hit_wait = maxf(0.0, _hit_wait - delta)
	_shake = move_toward(_shake, 0.0, delta * 3.5)
	if _pull >= 0.0:
		_pull += delta
		if input_locked or hand() != "bow":
			_pull = -1.0
	camera.fov = lerpf(camera.fov, 72.0 - 14.0 * clampf(_pull, 0.0, 1.0), 0.15)
	if input_locked or builder.active:
		_attacking = false
	elif _attacking:
		_hit()  # the button is held down

# --- survival ---

## The stats dictionary the pure survival system works on.
func _stats() -> Dictionary:
	return {
		"health": health,
		"max_health": MAX_HEALTH,
		"hunger": hunger,
		"thirst": thirst,
		"stamina": stamina,
		"temperature": temperature,
		"radiation": radiation,
		"bleeding": bleeding,
	}

func _apply_stats(stats: Dictionary) -> void:
	health = stats["health"]
	hunger = stats["hunger"]
	thirst = stats["thirst"]
	stamina = stats["stamina"]
	temperature = stats["temperature"]
	radiation = stats["radiation"]
	bleeding = maxf(0.0, stats["bleeding"] - get_process_delta_time() / 40.0)  # a small wound closes by itself

## True when the player stands near a bonfire (the fire warms them up).
func _is_near_fire() -> bool:
	for node in get_tree().get_nodes_in_group("bonfire"):
		var fire := node as Node3D
		if fire != null and fire.is_lit() and global_position.distance_to(fire.global_position) <= 4.0:
			return true
	return false

## Resting near a fire, a tent, a bed or a rug heals, but not on an empty stomach.
func _is_comfortable() -> bool:
	if hunger <= 0.0 or thirst <= 0.0 or temperature <= Config.CRITICAL_THRESHOLD:
		return false
	return _is_near_fire() or get_tree().get_nodes_in_group("comfort").any(
			func(n: Node3D) -> bool: return n.global_position.distance_to(global_position) < 3.5)

## The best workbench within reach: 0 = none.
func bench_level() -> int:
	var best := 0
	for node in get_tree().get_nodes_in_group("workbench"):
		if node.global_position.distance_to(global_position) < 5.0:
			best = maxi(best, node.level())
	return best

func is_near(group: String) -> bool:
	return get_tree().get_nodes_in_group(group).any(
			func(n: Node3D) -> bool: return n.global_position.distance_to(global_position) < 5.0)

func set_home(pos: Vector3) -> void:
	has_bed = true
	_spawn_pos = pos
	GameEvents.show_message("ستعود إلى هذا السرير بعد الموت")

## Where to wake up: the bed, as long as it stands, else the start.
func _home() -> Vector3:
	if not has_bed:
		return _spawn_pos
	for node: Node3D in get_tree().get_nodes_in_group("comfort"):
		if node.kind == "bed" and not node.is_queued_for_deletion() \
				and Vector2(node.global_position.x - _spawn_pos.x, node.global_position.z - _spawn_pos.z).length() < 1.0:
			return node.global_position + Vector3(0, 0.6, 0)
	has_bed = false
	_spawn_pos = get_parent().start_spot()
	return _spawn_pos

func _tick_survival(delta: float) -> void:
	# The verified tick (js/player/survival.ts): hunger, thirst, temperature,
	# radiation, starvation/dehydration damage and natural regen.
	var stats := _stats()
	var result := Survival.tick(stats, delta, {
		"sprinting": _is_sprinting,
		"near_fire": _is_near_fire(),
		"is_night": _is_night,
		"in_water": is_swimming(),
		"is_raining": get_parent().weather.is_raining() and not get_parent().weather.is_sheltered(),
		"in_radiation": get_parent().is_radioactive(global_position),
	})

	# The stamina rules come from the same port (js/player/stamina.ts).
	Stamina.update(stats, delta, {
		"want_sprint": _is_sprinting,
		"freezing": result["freezing"],
	})
	# Warm clothes slow the cold down, a suit keeps the radiation out.
	var safe := Inventory.protection()
	stats["temperature"] += maxf(0.0, temperature - stats["temperature"]) * safe["cold"]
	stats["radiation"] -= maxf(0.0, stats["radiation"] - radiation) * safe["rad"]
	if stats["health"] > 0.0 and _is_comfortable():
		stats["health"] = minf(MAX_HEALTH, stats["health"] + COMFORT_HEAL * delta)
	_apply_stats(stats)
	_warn_about(result["events"])
	if get_parent().is_radioactive(global_position):
		_geiger -= delta
		if _geiger <= 0.0:
			_geiger = 0.5
			Sfx.play("geiger")
			if radiation > 5.0 and radiation < 6.5:
				GameEvents.show_message("إشعاع! البدلة الصفراء تحميك")
	if result["freezing"] and not _was_freezing:
		GameEvents.show_message("أنت تتجمد من البرد! اقترب من نار المخيم")
	_was_freezing = result["freezing"]

	# Thirst, hunger, cold and bleeding damage the health inside the tick, so
	# the death check belongs here as well as in take_damage().
	if health <= 0.0:
		_die()
	else:
		_push_stats()

func _warn_about(events: Array) -> void:
	for event in events:
		match event["to"]:
			Survival.STATE_THIRSTY:
				GameEvents.show_message("أنت عطشان. " + _how("drink_water", "الماء", "لتشرب"))
			Survival.STATE_HUNGRY:
				GameEvents.show_message("أنت جائع. " + _how("eat_food", "الطعام", "لتأكل"))
			Survival.STATE_DEHYDRATED, Survival.STATE_STARVING, Survival.STATE_CRITICAL:
				GameEvents.show_message("ابحث عن طعام وماء فورًا!")

## A phone has no button for eating: the belt does it.
func _how(action: String, item: String, why: String) -> String:
	return "اختر %s من الشريط" % item if Controls.touch else "اضغط %s %s" % [Controls.key_name(action), why]

func _push_stats(force := false) -> void:
	var h := int(health)
	var hu := int(hunger)
	if force or h != _last_health_int:
		_last_health_int = h
		GameEvents.notify_player_health(health, MAX_HEALTH)
	if force or hu != _last_hunger_int:
		_last_hunger_int = hu
		GameEvents.notify_player_hunger(hunger, MAX_HUNGER)
	GameEvents.notify_player_vitals(thirst, stamina, temperature)
	GameEvents.notify_radiation(radiation)

## After loading: show the restored values at once.
func refresh_hud() -> void:
	_push_stats(true)

func take_damage(amount: float, silent := false) -> void:
	if amount <= 0.0:
		return
	health = clampf(health - amount, 0.0, MAX_HEALTH)
	_push_stats()
	if not silent and health < 30.0 and health > 0.0:
		GameEvents.show_message("صحتك منخفضة! " + _how("heal", "الضماد", "للعلاج"))
	if health <= 0.0:
		_die()

func heal(amount: float) -> void:
	health = clampf(health + amount, 0.0, MAX_HEALTH)
	_push_stats()

## An animal or a guard hit the player.
func hurt(amount: float, bleeds := false) -> void:
	Sfx.play("hurt")
	GameEvents.notify_hurt(amount)
	_shake = 1.0
	visual.flinch()
	var before := health
	take_damage(amount * (1.0 - Inventory.protection()["hit"]))
	if bleeds and health > 0.0 and health < before:
		if bleeding <= 0.0:
			GameEvents.show_message("أنت تنزف! " + _how("heal", "الضماد", "للعلاج"))
		bleeding = 1.0

## Wolves keep away from fire.
func has_fire() -> bool:
	return hand() == "torch" or _is_near_fire()

func _die() -> void:
	var lost := Inventory.take_all()
	get_parent().drop_sack(global_position, lost)
	GameEvents.show_message("لقد متّ. " + ("أغراضك في حقيبة حيث سقطت" if not lost.is_empty() else "عدت إلى نقطة البداية"))
	global_position = _home()
	velocity = Vector3.ZERO
	_fall_speed = 0.0
	# The same respawn values as the JS game (doRevive in js/game.js).
	crouching = false
	GameEvents.notify_death()
	health = MAX_HEALTH
	hunger = 80.0
	thirst = 80.0
	stamina = 100.0
	temperature = 90.0
	radiation = 0.0
	bleeding = 0.0
	_push_stats(true)

func _track_fall() -> void:
	if not is_on_floor() and velocity.y < _fall_speed:
		_fall_speed = velocity.y

func _apply_fall_damage() -> void:
	if is_on_floor() and not _was_on_floor:
		if _fall_speed < -12.0:
			var dmg := (-_fall_speed - 12.0) * 8.0
			# First, so that a warning or the death message stays on the screen.
			GameEvents.show_message("ضرر السقوط: %d" % int(dmg))
			take_damage(dmg)
		_landing = clampf(-_fall_speed * 0.018, 0.0, 0.22)
		_fall_speed = 0.0
	_was_on_floor = is_on_floor()

func _use_heal(only := "") -> void:
	if health >= MAX_HEALTH and bleeding <= 0.0:
		GameEvents.show_message("صحتك كاملة")
		return
	if only != "bandage" and Inventory.consume("syringe"):
		heal(50.0)
		GameEvents.show_message("استخدمت الحقنة: +50 صحة")
	elif only != "syringe" and Inventory.consume("bandage"):
		bleeding = 0.0
		heal(25.0)
		GameEvents.show_message("استخدمت الضماد: +25 صحة")
	else:
		GameEvents.show_message("لا يوجد ضماد ولا حقنة")

func _eat_food() -> void:
	if hunger >= MAX_HUNGER:
		GameEvents.show_message("لست جائعًا")
		return
	for item in ["cooked_meat", "canned_food", "berry"]:
		if Inventory.has(item):
			use_item(item)
			return
	GameEvents.show_message("لا يوجد طعام")

## Eats, drinks or applies one item from the bag.
func use_item(item: String) -> bool:
	if item == "syringe" or item == "bandage":
		_use_heal(item)
		return true
	if Items.get_food_def(item).is_empty() or not Inventory.consume(item):
		return false
	_apply_food(item)
	Sfx.play("drink" if item == "water" else "eat")
	GameEvents.show_message("%s %s" % ["شربت" if item == "water" else "أكلت", Texts.item(item)])
	return true

func _drink_water() -> void:
	if thirst >= Config.MAX_THIRST:
		GameEvents.show_message("لست عطشان")
		return
	if not use_item("water"):
		GameEvents.show_message("لا يوجد ماء")

## What a food or drink restores comes from data/seed/consumables.json.
func _apply_food(item: String) -> void:
	var def := Items.get_food_def(item)
	hunger = clampf(hunger + float(def.get("hungerRestore", 0)), 0.0, MAX_HUNGER)
	thirst = clampf(thirst + float(def.get("thirstRestore", 0)), 0.0, Config.MAX_THIRST)
	health = clampf(health + float(def.get("healthRestore", 0)), 1.0, MAX_HEALTH)
	_push_stats(true)

# --- movement / camera / anim (unchanged) ---

func _apply_gravity(delta: float) -> void:
	if is_swimming():
		# Float at the surface instead of sinking.
		velocity.y = lerpf(velocity.y, clampf((-SWIM_DEPTH - global_position.y) * 4.0, -2.0, 3.0), 0.2)
		_fall_speed = 0.0
	elif not is_on_floor():
		velocity.y -= gravity * delta

func is_swimming() -> bool:
	return global_position.y < -SWIM_DEPTH + 0.1

## Far out the sea is too rough to swim on.
func _keep_on_map() -> void:
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > MAP_RADIUS:
		flat = flat.normalized() * MAP_RADIUS
		global_position.x = flat.x
		global_position.z = flat.y
		GameEvents.show_message("البحر هائج هنا. ارجع!")

func _handle_jump() -> void:
	if not input_locked and Input.is_action_just_pressed("jump") and is_on_floor() and stamina >= Config.JUMP_DRAIN:
		velocity.y = JUMP_VELOCITY
		crouching = false
		stamina -= Config.JUMP_DRAIN

func _handle_movement(delta: float) -> void:
	var input_dir := Vector2.ZERO if input_locked else (Input.get_vector("move_left", "move_right", "move_forward", "move_back") + stick).limit_length()
	var wants_sprint := Input.is_action_pressed("sprint")
	if not wants_sprint:
		_sprint_locked = false
	elif stamina < Config.MINIMUM_SPRINT_STAMINA:
		_sprint_locked = true
	_is_sprinting = wants_sprint and not _sprint_locked and input_dir.length() > 0.1
	if _is_sprinting:
		crouching = false
	var speed := RUN_SPEED if _is_sprinting else (WALK_SPEED * 0.5 if crouching else WALK_SPEED)
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y))  # half a push walks slowly
	if is_swimming():
		speed *= 0.5
	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, speed * 8.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, speed * 8.0 * delta)

func _face_movement_direction() -> void:
	var flat_velocity := Vector3(velocity.x, 0.0, velocity.z)
	if flat_velocity.length_squared() > 0.1:
		var heading := atan2(-velocity.x, -velocity.z) - rotation.y
		visual.rotation.y = lerp_angle(visual.rotation.y, heading, 0.15)

## Head bob, sideways lean and landing dip — all in code, so the view never
## snaps to an animation.
func _move_camera(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor():
		_bob += speed * delta * 1.7
		if speed > 1.0 and _bob > _step_at:
			_step_at = _bob + PI
			Sfx.play("step_wood" if global_position.y > get_parent().terrain.height_at(global_position.x, global_position.z) + 0.15 else "step",
					Vector3.INF, -12.0 if crouching else -4.0)
	_landing = move_toward(_landing, 0.0, delta * 0.8)
	var amount := clampf(speed / RUN_SPEED, 0.0, 1.0)
	var sway := Vector3(cos(_bob * 0.5) * 0.045, -absf(sin(_bob * 0.5)) * 0.065, 0) * amount
	var side := clampf(Input.get_axis("move_left", "move_right") + stick.x, -1.0, 1.0)
	camera.rotation.z = lerpf(camera.rotation.z, -side * 0.018, 0.12)
	if first_person:
		camera.position = sway - Vector3(0, _landing, 0)
	else:
		camera.position = _third_person_spot()

	camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.05 * _shake
	_hand_swing = move_toward(_hand_swing, 0.0, delta * 2.8)
	var chop := sin(_hand_swing * PI)
	_hands.position = Vector3(0.30, -0.27, -0.52) - sway * 0.7 + Vector3(-0.14, 0.05, -0.16) * chop + Vector3(-0.10, 0.04, 0.10) * clampf(_pull, 0.0, 1.0)
	_hands.rotation = Vector3(-1.0 * chop, 0.35 * chop, 0.15 * chop)

## Behind the right shoulder; moves closer when something is in the way.
func _third_person_spot() -> Vector3:
	var from := camera_pivot.global_position
	var to := camera_pivot.to_global(THIRD_PERSON_OFFSET)
	var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, to, INTERACT_MASK))
	if hit.is_empty():
		return THIRD_PERSON_OFFSET
	var free := from.distance_to(hit.position) / from.distance_to(to)
	return THIRD_PERSON_OFFSET * maxf(free - 0.08, 0.1)

## Lifts the player over low edges (foundations, door sills).
func _step_up(delta: float) -> void:
	var ahead := Vector3(velocity.x, 0, velocity.z) * delta
	if not is_on_floor() or ahead.length() < 0.001 or not test_move(global_transform, ahead):
		return
	ahead += ahead.normalized() * 0.12
	var lifted := global_transform.translated(Vector3(0, STEP_HEIGHT, 0))
	if test_move(global_transform, Vector3(0, STEP_HEIGHT, 0)) or test_move(lifted, ahead):
		return
	var landing := KinematicCollision3D.new()
	if test_move(lifted.translated(ahead), Vector3(0, -STEP_HEIGHT, 0), landing) and landing.get_normal().y > 0.7:
		global_position.y += STEP_HEIGHT + landing.get_travel().y + 0.01

# --- hands ---

## Swings the tool at whatever is in front of the eyes.
func _hit() -> void:
	if _hit_wait > 0.0:
		return
	var tool := hand()
	var weapon := ToolRules.melee(tool)
	_hit_wait = weapon[2]
	var from := camera.global_position
	var prey := _alive_ahead(weapon[1])
	if prey != null:
		swing()
		Sfx.play("punch", prey.global_position)
		GameEvents.notify_hit(prey.hurt(weapon[0]))
		if ToolRules.HITS.has(tool):
			Inventory.wear_out(belt_slot)
		return
	# In third person the camera stands further back than the eyes.
	var reach := INTERACT_RANGE + from.distance_to(camera_pivot.global_position)
	var to := from + -camera.global_transform.basis.z * reach
	var query := PhysicsRayQueryParameters3D.create(from, to, INTERACT_MASK | 16)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	var collider: Object = result.get("collider")
	if collider != null and collider.has_method("gather"):
		_gather_from(collider, result["position"])
	else:
		Sfx.play("swing", Vector3.INF, -6.0)
	swing()

## The living thing in front of the player. A near miss still counts: nobody
## aims well at a running wolf.
func _alive_ahead(reach: float) -> Node3D:
	var eyes := camera_pivot.global_position
	var ahead := -camera.global_basis.z
	var best: Node3D = null
	var nearest := reach
	for node: Node3D in get_tree().get_nodes_in_group("creature"):
		var way := node.global_position + Vector3(0, 0.7, 0) - eyes
		var far := way.length() - 0.5
		if node.is_dead() or far > nearest or way.normalized().dot(ahead) < (0.80 if far < 1.6 else 0.90):
			continue
		var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, eyes + way, 5))
		if wall.is_empty():
			nearest = far
			best = node
	return best

## Lets the arrow go: the longer the pull, the faster it flies.
func _release_bow() -> void:
	var pull := _pull
	_pull = -1.0
	if pull < 0.2 or hand() != "bow" or not Inventory.consume("arrow"):
		return
	swing()
	Sfx.play("bow")
	_launch({"id": "arrow", "count": 1}, lerpf(16.0, 46.0, clampf(pull / 0.9, 0.0, 1.0)), ToolRules.ARROW * lerpf(0.5, 1.0, clampf(pull / 0.9, 0.0, 1.0)))
	Inventory.wear_out(belt_slot)

func _throw_spear() -> void:
	if _hit_wait > 0.0:
		return
	_hit_wait = 0.8
	var item := Inventory.bag().at(belt_slot).duplicate()
	item["wear"] = int(item.get("wear", 0)) + 3
	Inventory.bag().take(belt_slot, 1)
	Inventory.changed.emit()
	swing()
	Sfx.play("swing")
	_launch(item, 24.0, 50.0)

func _launch(item: Dictionary, speed: float, damage: float) -> void:
	var arrow := Arrow.new()
	arrow.item = item
	arrow.damage = damage
	arrow.velocity = -camera.global_basis.z * speed + Vector3(0, 1.0, 0)
	arrow.position = camera_pivot.global_position - camera.global_basis.z * 0.6
	get_parent().add_child(arrow)

func _shoot() -> void:
	if _hit_wait > 0.0:
		return
	_hit_wait = 0.35
	if not Inventory.consume("ammo"):
		Sfx.play("click")
		GameEvents.show_message("لا يوجد رصاص")
		return
	var from := camera_pivot.global_position
	var to := from - camera.global_basis.z * 70.0
	var result := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 21))
	if not result.is_empty():
		to = result["position"]
		if result["collider"].has_method("hurt"):
			GameEvents.notify_hit(result["collider"].hurt(ToolRules.BULLET))
		else:
			Fx.burst(get_parent(), to, Color(0.7, 0.68, 0.62))
	var muzzle := from - camera.global_basis.z * 0.8 + camera.global_basis.x * 0.2 - camera.global_basis.y * 0.15
	Fx.trail(get_parent(), muzzle, to)
	Fx.flash(get_parent(), muzzle, Color(1.0, 0.8, 0.4))
	Sfx.play("shot")
	turn_view(Vector2(randf_range(-0.01, 0.01), -0.03))
	swing()
	Inventory.wear_out(belt_slot)

## Doors, boxes and the cupboard; anything else is a hit.
func _interact() -> void:
	var node := builder.target()
	if node != null and node.has_method("interact") and not node.prompt().is_empty():
		node.interact()
	elif hand() == "spear":
		_throw_spear()
	else:
		_hit()

func _gather_from(node: Object, at := Vector3.INF) -> void:
	var tool := hand()
	var power := ToolRules.power(node.tool_kind(), tool)
	var hits := 2 if node.is_sweet(at) else 1
	var drops: Dictionary = node.drops(power, hits)
	if drops.is_empty():
		return
	if not drops.keys().any(func(item: String) -> bool: return Inventory.room_for(item) > 0):
		GameEvents.show_message("الحقيبة ممتلئة!")
		return
	node.gather(power, hits)
	node.move_mark(at)
	var chips: Array = {"Axe": ["chop", Color(0.72, 0.52, 0.32)], "Pickaxe": ["stone", Color(0.62, 0.61, 0.66)], "Any": ["metal", Color(0.62, 0.42, 0.28)]} \
			.get(node.tool_kind(), ["leaves", Color(0.42, 0.58, 0.26)])
	Sfx.play(chips[0], at if at.is_finite() else global_position)
	Fx.burst(get_parent(), at if at.is_finite() else node.global_position + Vector3(0, 0.6, 0), chips[1], 16 if hits == 2 else 8)
	if hits == 2:
		Sfx.play("metal", Vector3.INF, -12.0)
	stamina = maxf(0.0, stamina - Config.GATHER_DRAIN)
	var gained: PackedStringArray = []
	for item in drops:
		var got := Inventory.add_up_to(item, int(drops[item]))
		if got > 0:
			gained.append("+%d %s" % [got, Texts.item(item)])
	var better := ""
	for id in ToolRules.GATHER.get(node.tool_kind(), {}):
		if Inventory.has(id):
			better = id
	if power == 1 and not _told_about_tools and not better.is_empty():
		_told_about_tools = true
		GameEvents.show_message("أمسك «%s» من الشريط لتجمع أكثر" % Texts.item(better))
	elif not gained.is_empty():
		GameEvents.show_message("   ".join(gained))
	if ToolRules.HITS.has(tool):
		Inventory.wear_out(belt_slot)
