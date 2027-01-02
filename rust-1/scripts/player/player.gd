extends CharacterBody3D
## The player: walking, looking, the belt, gathering, food and the body.
## Fighting is in combat.gd, building in builder.gd, the arm in hands.gd.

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
const LAB_DOSE := 3.0  # radiation per second, on top of the common rule
const DOSE_FADES := 1.5  # per second outside, on top of the common rule
const SICK_FROM := 25.0  # from this dose on it hurts, more with every step
const SICK_DAMAGE := 8.0  # health per second at the full dose
const SYRINGE_CLEANS := 50.0
const MAP_RADIUS := 168.0
const WORLD_FLOOR := -50.0  # below this the player has left the map

const STEP_HEIGHT := 0.62  # walks up onto foundations without jumping
const Builder := preload("res://scripts/player/builder.gd")
const Combat := preload("res://scripts/player/combat.gd")
const Hands := preload("res://scripts/player/hands.gd")
const STEP_LENGTH := 2.1  # metres between two footsteps
const SHAKE := 0.045
const PAD_LOOK := 2.6  # radians per second with the stick fully pushed

const MAX_HEALTH := 100.0
const MAX_HUNGER := 100.0

# The verified survival system (port of js/player/survival.ts). The player's
# own numbers below stay as they are, but the tick now also drives thirst,
# stamina, temperature and radiation with the same rules as the JS game.
const Survival := preload("res://scripts/core/survival.gd")
const Stamina := preload("res://scripts/core/stamina.gd")
const Damage := preload("res://scripts/core/damage.gd")
const Items := preload("res://scripts/core/items.gd")
const Config := preload("res://scripts/core/config.gd")

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var visual: Node3D = $Visual

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var builder: Builder
var combat: Combat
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
var _hands: Hands
## The chosen belt slot, -1 = bare hands.
var belt_slot := 0
var _slot_before := -1
var _hand := ""  # the item the hand was last set up for
var _told_about_tools := false
var _hit_wait := 0.0
var _bob := 0.0
var _landing := 0.0
var _shake := 0.0
var _walked := 0.0
var _spawn_pos := Vector3.ZERO
var _start_pos := Vector3.ZERO  # used when there is no bed
var _was_on_floor := true
var _fall_speed := 0.0
var _last_health_int := -1
var _last_hunger_int := -1
var _is_sprinting := false
var _sprint_locked := false  # exhausted: release Shift before sprinting again
var _is_night := false
var _was_freezing := false
var _torch_light: OmniLight3D
var _geiger := 0.0

func _ready() -> void:
	add_to_group("player")
	_spawn_pos = global_position
	_start_pos = global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	floor_max_angle = deg_to_rad(50.0)  # the stairs rise at 45
	floor_snap_length = 0.4
	builder = Builder.new()
	add_child(builder)
	combat = Combat.new()
	add_child(combat)
	_setup_torch()
	_setup_hands()
	_apply_view()
	_push_stats(true)
	Inventory.changed.connect(sync_hand)
	Inventory.worn_changed.connect(_show_clothes)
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

## The world tells the player when the cold part of the night is on.
func set_night(night: bool) -> void:
	if night and not _is_night:
		GameEvents.show_message(tr("حلّ الليل. الذئاب تخاف النار، فابقَ قربها!"))
	_is_night = night

func _setup_hands() -> void:
	_hands = Hands.new()
	camera.add_child(_hands)

## The clothes and the shield are seen on the body and the arm.
func _show_clothes() -> void:
	visual.wear(Clothing.suit(Inventory.worn["body"])["look"])
	visual.show_tool(hand())
	visual.show_shield(not Inventory.worn["shield"].is_empty())
	_hands.show_shield(not Inventory.worn["shield"].is_empty())

## Who the player chose to be (see Looks).
func set_look(look: Dictionary) -> void:
	visual.set_look(look)
	_hands.show_skin(Looks.SKINS[look["skin"]])
	_show_clothes()

## The camera jumps a little when something hits.
func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)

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

## Goes through the belt; after the last slot comes the empty hand.
func _next_slot(step: int) -> void:
	choose(posmod(belt_slot + 1 + step, Inventory.BELT + 1) - 1)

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
	elif Fixtures.ALL.has(id):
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
		GameEvents.show_message(tr("اضغط %s واصنع مخطط بناء أولًا — 20 خشب") % Controls.hint("craft_menu"))

## True for what is eaten, drunk or put on a wound.
static func is_usable(id: String) -> bool:
	return id == "syringe" or not Items.get_food_def(id).is_empty()

## Uses what is in the hand. False when it is something to hit with.
func _use_hand() -> bool:
	var id := hand()
	var target := builder.target()
	if id == "hammer" and target != null and target.has_method("set_tier"):
		builder.upgrade()
		return true
	if not is_usable(id):
		return false
	if _hit_wait <= 0.0:
		_hit_wait = HIT_COOLDOWN
		swing()
		if not _is_full(id):
			use_item(id, belt_slot)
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

## Shows an item in the hand; "" is the empty hand.
func hold(item: String) -> void:
	_hands.hold(item)
	visual.show_tool(item)

func swing() -> void:
	_hands.chop()
	visual.chop()

func can_afford(cost: Dictionary) -> bool:
	for item in cost:
		if not Inventory.has(item, cost[item]):
			return false
	return true

func _apply_view() -> void:
	visual.visible = not first_person
	_hands.visible = first_person

func set_spawn(pos: Vector3) -> void:
	_spawn_pos = pos

## Puts the player somewhere and makes it the place of the first start.
func place_at(pos: Vector3) -> void:
	global_position = pos
	_start_pos = pos
	set_spawn(pos)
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
		combat.release()
	# A finger also sends mouse events, in a phone browser even real ones;
	# TouchControls already handles it.
	if input_locked or (event is InputEventMouse and (Controls.touch or event.device == InputEvent.DEVICE_ID_EMULATION)):
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if builder.wheel.visible:
			builder.wheel.push(event.relative)
		else:
			_look(event)
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			_next_slot(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		_next_slot(1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
		return
	for i in Inventory.BELT:
		if event.is_action_pressed("belt_%d" % (i + 1)):
			press_slot(i)
			return
	var click := event.is_action_pressed("attack")
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("toggle_camera"):
		first_person = not first_person
		_apply_view()
	elif event.is_action_pressed("build_open"):
		_toggle_plan()
	elif builder.active:
		_build_input(event, click)
	elif click:
		if not combat.pull() and not _use_hand():
			_attacking = true
			_hit()
	elif event.is_action_pressed("interact"):
		_interact()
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
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if not input_locked and look != Vector2.ZERO:
		turn_view(look * look.length() * PAD_LOOK * Controls.mouse_speed * delta)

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
	visual.animate(Vector2(velocity.x, velocity.z).length(), is_on_floor(), delta)
	_move_camera(delta)
	_make_steps(delta)
	_hit_wait = maxf(0.0, _hit_wait - delta)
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
	bleeding = stats["bleeding"]

## Too hungry or too thirsty to get well at a fire.
func is_starving() -> bool:
	return hunger < Config.HUNGER_HUNGRY or thirst < Config.THIRST_THIRSTY

## True when the player stands near a bonfire (the fire warms them up).
func _is_near_fire() -> bool:
	for node in get_tree().get_nodes_in_group("bonfire"):
		var fire := node as Node3D
		if fire != null and global_position.distance_to(fire.global_position) <= 4.0:
			return true
	return false

## Inside the laboratory without the suit that keeps it out. Ticks like a counter.
func _in_radiation() -> bool:
	if not get_parent().is_radioactive(global_position) or Clothing.suit(Inventory.worn["body"]).get("sealed", false):
		_geiger = 0.0
		return false
	if _geiger <= 0.0:
		if radiation < 2.0:
			GameEvents.show_message(tr("إشعاع! اخرج أو البس البدلة الواقية"))
		Sound.play("geiger")
		_geiger = 0.5
	_geiger -= get_process_delta_time()
	return true

func _tick_survival(delta: float) -> void:
	# The verified tick (js/player/survival.ts): hunger, thirst, temperature,
	# radiation, starvation/dehydration damage and natural regen.
	var stats := _stats()
	var weather: Weather = get_parent().weather
	var poisoned := _in_radiation()
	var result := Survival.tick(stats, delta, {
		"sprinting": _is_sprinting,
		"near_fire": _is_near_fire(),
		"is_night": _is_night or weather.in_snow(global_position),
		"is_raining": weather.wets(self),
		"in_water": is_swimming(),
		"in_radiation": poisoned,
	})
	if poisoned:
		stats["radiation"] = minf(Config.MAX_RADIATION, stats["radiation"] + LAB_DOSE * delta)
	else:
		stats["radiation"] = maxf(0.0, stats["radiation"] - DOSE_FADES * delta)
	if stats["radiation"] > SICK_FROM:
		Damage.apply_damage(stats, SICK_DAMAGE * inverse_lerp(SICK_FROM, Config.MAX_RADIATION, stats["radiation"]) * delta, Damage.Type.RADIATION)

	# The stamina rules come from the same port (js/player/stamina.ts).
	Stamina.update(stats, delta, {
		"want_sprint": _is_sprinting,
		"freezing": result["freezing"],
	})
	# Clothes keep a part of the warmth that would be lost.
	if stats["temperature"] < temperature:
		stats["temperature"] = lerpf(stats["temperature"], temperature, Clothing.suit(Inventory.worn["body"])["warmth"])
	_apply_stats(stats)
	_warn_about(result["events"])
	if result["freezing"] and not _was_freezing:
		GameEvents.show_message(tr("أنت تتجمد من البرد! اقترب من نار أو البس ثيابًا أدفأ"))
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
				GameEvents.show_message(tr("أنت عطشان. ") + _how("drink_water", "الماء", "لتشرب"))
			Survival.STATE_HUNGRY:
				GameEvents.show_message(tr("أنت جائع. ") + _how("eat_food", "الطعام", "لتأكل"))
			Survival.STATE_DEHYDRATED, Survival.STATE_STARVING, Survival.STATE_CRITICAL:
				GameEvents.show_message("ابحث عن طعام وماء فورًا!")

## A phone has no button for eating: the belt does it.
func _how(action: String, item: String, why: String) -> String:
	return tr("اختر %s من الشريط") % tr(item) if Controls.touch else tr("اضغط %s %s") % [Controls.key_name(action), tr(why)]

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

## After loading: show the restored values at once.
func refresh_hud() -> void:
	_push_stats(true)

func take_damage(amount: float, silent := false) -> void:
	if amount <= 0.0:
		return
	health = clampf(health - amount, 0.0, MAX_HEALTH)
	_push_stats()
	if not silent and health < 30.0 and health > 0.0:
		GameEvents.show_message(tr("صحتك منخفضة! ") + _how("heal", "الضماد", "للعلاج"))
	if health <= 0.0:
		_die()

func heal(amount: float) -> void:
	health = clampf(health + amount, 0.0, MAX_HEALTH)
	_push_stats()

func _die() -> void:
	GameEvents.show_message(tr("لقد متّ. أغراضك في حقيبة حيث سقطت") if _drop_bag() else tr("لقد متّ. عدت إلى نقطة البداية"))
	Sound.play("death_person")
	_check_bed()
	global_position = _spawn_pos
	velocity = Vector3.ZERO
	_fall_speed = 0.0
	# The same respawn values as the JS game (doRevive in js/game.js).
	health = MAX_HEALTH
	hunger = 80.0
	thirst = 80.0
	stamina = 100.0
	temperature = 90.0
	radiation = 0.0
	bleeding = 0.0
	_push_stats(true)

## A bed that is gone is no place to come back to.
func _check_bed() -> void:
	if _spawn_pos.distance_to(_start_pos) > 0.5 and not get_parent().has_bed_near(_spawn_pos):
		_spawn_pos = _start_pos

## Everything behind the belt stays where the player died. True when there was something.
func _drop_bag() -> bool:
	var world := get_parent()
	if Creatures.difficulty(world.difficulty)["keep_bag"]:
		return false
	var lost := Inventory.take_all_behind_belt()
	if lost.is_empty():
		return false
	var at: Vector3 = world.reachable(global_position)
	at.y = maxf(at.y, maxf(world.terrain.height_at(at.x, at.z), 0.0))
	world.add_structure("Bag", at, 0.0, {"items": lost})
	return true

func _track_fall() -> void:
	if not is_on_floor() and velocity.y < _fall_speed:
		_fall_speed = velocity.y

func _apply_fall_damage() -> void:
	if is_on_floor() and not _was_on_floor:
		if _fall_speed < -12.0:
			var dmg := (-_fall_speed - 12.0) * 8.0
			# First, so that a warning or the death message stays on the screen.
			GameEvents.show_message(tr("ضرر السقوط: %d") % int(dmg))
			take_damage(dmg)
		_landing = clampf(-_fall_speed * 0.018, 0.0, 0.22)
		_fall_speed = 0.0
	_was_on_floor = is_on_floor()

func _use_heal(only := "") -> void:
	if health >= MAX_HEALTH and bleeding <= 0.0 and radiation < 1.0:
		GameEvents.show_message("صحتك كاملة")
		return
	if only != "bandage" and Inventory.consume("syringe"):
		heal(50.0)
		radiation = maxf(0.0, radiation - SYRINGE_CLEANS)
		Sound.play("craft")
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
	for spoiled in [false, true]:  # rotten food only when there is nothing else
		for item in ["stew", "cooked_meat", "jerky", "fried_egg", "canned_food", "carrot", "berry"]:
			if Inventory.has(item) and Inventory.is_spoiled(Inventory.freshest(item)) == spoiled:
				use_item(item)
				return
	GameEvents.show_message("لا يوجد طعام")

## Eats, drinks or applies one item from the bag: from this slot, or the freshest.
func use_item(item: String, slot := -1) -> bool:
	if item == "syringe" or item == "bandage":
		_use_heal(item)
		return true
	if slot < 0:
		slot = Inventory.freshest(item)
	var harm := Inventory.spoiled_harm(slot)
	if Items.get_food_def(item).is_empty() or not Inventory.take_one(slot):
		return false
	_apply_food(item)
	Sound.play("drink" if item == "water" else "eat")
	GameEvents.notify_deed("eat:" + item)
	if harm > 0.0:
		GameEvents.show_message(tr("كان هذا فاسدًا! خسرت %d صحة") % int(harm))
		take_damage(harm, true)
	else:
		GameEvents.show_message((tr("شربت %s") if item == "water" else tr("أكلت %s")) % Texts.item(item))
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
		stamina -= Config.JUMP_DRAIN

func _handle_movement(delta: float) -> void:
	var input_dir := Vector2.ZERO if input_locked else (Input.get_vector("move_left", "move_right", "move_forward", "move_back") + stick).limit_length()
	var wants_sprint := Input.is_action_pressed("sprint")
	if not wants_sprint:
		_sprint_locked = false
	elif stamina < Config.MINIMUM_SPRINT_STAMINA:
		_sprint_locked = true
	_is_sprinting = wants_sprint and not _sprint_locked and input_dir.length() > 0.1
	var speed := RUN_SPEED if _is_sprinting else WALK_SPEED
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y))  # half a push walks slowly
	speed *= Clothing.suit(Inventory.worn["body"])["speed"]
	if is_swimming():
		speed *= 0.5
	elif combat.drawn >= 0.0:
		speed = minf(speed, WALK_SPEED * 0.7)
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
	_landing = move_toward(_landing, 0.0, delta * 0.8)
	var amount := clampf(speed / RUN_SPEED, 0.0, 1.0)
	var sway := Vector3(cos(_bob * 0.5) * 0.045, -absf(sin(_bob * 0.5)) * 0.065, 0) * amount
	var side := clampf(Input.get_axis("move_left", "move_right") + stick.x, -1.0, 1.0)
	camera.rotation.z = lerpf(camera.rotation.z, -side * 0.018, 0.12)
	if first_person:
		camera.position = sway - Vector3(0, _landing, 0)
	else:
		camera.position = _third_person_spot()

	_shake = move_toward(_shake, 0.0, delta * 2.5)
	camera.h_offset = randf_range(-SHAKE, SHAKE) * _shake
	camera.v_offset = randf_range(-SHAKE, SHAKE) * _shake
	_hands.animate(sway, combat.pulled(), delta)

func _make_steps(delta: float) -> void:
	if not is_on_floor():
		return
	_walked += Vector2(velocity.x, velocity.z).length() * delta
	if _walked > STEP_LENGTH:
		_walked = 0.0
		var road := absf(get_parent().terrain.road_offset(global_position.x, global_position.z)) < 4.5
		var built: bool = global_position.y > get_parent().terrain.height_at(global_position.x, global_position.z) + 0.12
		Sound.play("step_hard" if road or built else "step_grass")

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
	if _hit_wait > 0.0 or combat.swing():
		return
	_hit_wait = HIT_COOLDOWN
	var from := camera.global_position
	# In third person the camera stands further back than the eyes.
	var reach := INTERACT_RANGE + from.distance_to(camera_pivot.global_position)
	var to := from + -camera.global_transform.basis.z * reach
	var query := PhysicsRayQueryParameters3D.create(from, to, INTERACT_MASK)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	var collider: Object = result.get("collider")
	if collider != null and collider.has_method("gather"):
		_gather_from(collider)
	else:
		Sound.play("swing")
	swing()

## Doors, boxes and the cupboard; anything else is a hit.
func _interact() -> void:
	var node := builder.target()
	if node != null and node.has_method("interact") and not node.prompt().is_empty():
		node.interact()
	else:
		_hit()

func _gather_from(node: Object) -> void:
	var power := Weapons.gather_power(node.tool_group(), hand())
	if node.too_hard_for(power):
		GameEvents.show_message(tr("هذا المعدن قوي. تحتاج معولًا حديديًا"))
		Sound.play("clang")
		return
	var drops: Dictionary = node.drops(power)
	if drops.is_empty():
		return
	if not drops.keys().any(func(item: String) -> bool: return Inventory.room_for(item) > 0):
		GameEvents.show_message("الحقيبة ممتلئة!")
		return
	node.gather(power)
	Inventory.use_up(belt_slot)
	Sound.play("mine" if node.tool_group() == "Pickaxe" else "chop")
	if node.hits_left <= 0:
		Sound.play("tree" if node.tool_group() == "Axe" else "break")
	stamina = maxf(0.0, stamina - Config.GATHER_DRAIN)
	var gained: PackedStringArray = []
	for item in drops:
		var got := Inventory.add_up_to(item, int(drops[item]))
		if got > 0:
			gained.append("+%d %s" % [got, Texts.item(item)])
			GameEvents.notify_deed("gather:" + item, got)
	var tool := _unused_tool(node.tool_group()) if power == 1 and not _told_about_tools else ""
	if not tool.is_empty():
		_told_about_tools = true
		GameEvents.show_message(tr("أمسك «%s» من الشريط لتجمع الضعف") % Texts.item(tool))
	elif not gained.is_empty():
		GameEvents.show_message("   ".join(gained))

## A tool in the bag that would give more here, or "".
func _unused_tool(group: String) -> String:
	for tool in Weapons.TOOLS.get(group, {}):
		if Inventory.has(tool):
			return tool
	return ""
