extends CharacterBody3D
## Player controller (Phases 1-7).
## Movement, jump, sprint, first/third-person camera (V), building,
## gathering, survival stats (health/hunger), consumables, axe + torch.

const WALK_SPEED := 4.5
const RUN_SPEED := 8.0
const JUMP_VELOCITY := 6.0
const MOUSE_SENSITIVITY := 0.0025
const PITCH_LIMIT := 1.48353  # 85 degrees in radians

const BUILDING_SCENE := preload("res://scenes/world/building.tscn")
const TENT_SCENE := preload("res://scenes/world/tent.tscn")
const BONFIRE_SCENE := preload("res://scenes/world/bonfire.tscn")
const BUILDING_SIZE := 3.0
const BUILD_RANGE := 12.0
const BUILD_TARGET_CAMERA_LAYER := 1  # world/terrain layer
const INTERACT_MASK := 5  # world (1) + building (4)
const INTERACT_RANGE := 3.6  # from the eyes
const HIT_COOLDOWN := 0.45
const EYE_HEIGHT := 1.66
const THIRD_PERSON_OFFSET := Vector3(0.65, 0.35, 3.8)
const SWIM_DEPTH := 1.15  # the feet hang this far below the sea level (y = 0)
const MAP_RADIUS := 168.0
const WORLD_FLOOR := -50.0  # below this the player has left the map

# Blueprints: name -> {scene or "", cost, ghost size, y offset}
const BLUEPRINTS := [
	{"name": "Wall", "cost": {"wood": 10}, "ghost": Vector3(3, 3, 3), "y_off": 1.5},
	{"name": "Tent", "cost": {"wood": 50}, "ghost": Vector3(3.2, 2.6, 3.6), "y_off": 0.1},
	{"name": "Bonfire", "cost": {"wood": 30, "stone": 10}, "ghost": Vector3(1.8, 0.8, 1.8), "y_off": 0.05},
]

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

var build_mode := false
var blueprint_index := 0

var health := MAX_HEALTH
var hunger := MAX_HUNGER
var thirst := 100.0
var stamina := 100.0
var temperature := 100.0
var radiation := 0.0
var bleeding := 0.0

var _ghost: MeshInstance3D
var _ghost_target := Vector3.ZERO
var _ghost_valid := false
var _ghost_affordable := false
var _target_material := StandardMaterial3D.new()
var _grid := BUILDING_SIZE

var first_person := true
var _hands: Node3D
var _build_turn := 0.0
var _hit_wait := 0.0
var _bob := 0.0
var _landing := 0.0
var _hand_swing := 0.0
var _spawn_pos := Vector3.ZERO
var _was_on_floor := true
var _fall_speed := 0.0
var _last_health_int := -1
var _last_hunger_int := -1
var _is_sprinting := false
var _sprint_locked := false  # exhausted: release Shift before sprinting again
var _is_night := false
var _torch_light: OmniLight3D

func _ready() -> void:
	add_to_group("player")
	_spawn_pos = global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_setup_ghost()
	_setup_torch()
	_setup_hands()
	_apply_view()
	_push_stats(true)

func _setup_ghost() -> void:
	_ghost = MeshInstance3D.new()
	_ghost.name = "BuildGhost"
	_refresh_ghost_mesh()
	_target_material.albedo_color = Color(0.3, 0.9, 0.4, 0.35)
	_target_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_target_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_target_material.no_depth_test = true
	_ghost.material_override = _target_material
	_ghost.visible = false
	_ghost.top_level = true
	add_child(_ghost)

func _refresh_ghost_mesh() -> void:
	var size: Vector3 = BLUEPRINTS[blueprint_index]["ghost"]
	var mesh := BoxMesh.new()
	mesh.size = size
	_ghost.mesh = mesh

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
		_torch_light.light_energy = 2.4 if lit else 0.0

## The world tells the player when the cold part of the night is on.
func set_night(night: bool) -> void:
	if night and not _is_night:
		GameEvents.show_message("Night falls. Stay near a bonfire to keep warm!")
	_is_night = night

## The arm and the hatchet seen in first person.
func _setup_hands() -> void:
	_hands = Node3D.new()
	_hands.name = "Hands"
	camera.add_child(_hands)
	var arm := GameModels.show(GameModels.forearm(), 0.006)
	arm.rotation = Vector3(0.35, 0.30, 0)
	_hands.add_child(arm)
	var tool := GameModels.show(GameModels.hatchet(), 0.006)
	tool.rotation = Vector3(-0.42, 0.10, 0.12)
	tool.position = Vector3(-0.01, 0.03, -0.02)
	_hands.add_child(tool)
	for part: MeshInstance3D in _hands.get_children():
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _apply_view() -> void:
	visual.visible = not first_person
	_hands.visible = first_person

## Puts the player somewhere and makes it the respawn point.
func place_at(pos: Vector3) -> void:
	global_position = pos
	_spawn_pos = pos
	velocity = Vector3.ZERO

func _look(event: InputEventMouseMotion) -> void:
	rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
	camera_pivot.rotate_x(-event.relative.y * MOUSE_SENSITIVITY)
	camera_pivot.rotation.x = clampf(camera_pivot.rotation.x, -PITCH_LIMIT, PITCH_LIMIT)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(event)
		return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event.is_action_pressed("toggle_camera"):
		first_person = not first_person
		_apply_view()
		return
	if build_mode:
		_handle_build_input(event)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_hit()
	elif event.is_action_pressed("build_open"):
		_toggle_build_mode()
	elif event.is_action_pressed("heal"):
		_use_heal()
	elif event.is_action_pressed("eat_food"):
		_eat_food()
	elif event.is_action_pressed("drink_water"):
		_drink_water()

func _handle_build_input(event: InputEvent) -> void:
	if event.is_action_pressed("build_open") or event.is_action_pressed("cancel_build"):
		_toggle_build_mode()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("build_slot_1"):
		_select_blueprint(0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("build_slot_2"):
		_select_blueprint(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("build_slot_3"):
		_select_blueprint(2)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_place_blueprint()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_tick_survival(delta)

func _physics_process(delta: float) -> void:
	_apply_gravity(delta)
	_handle_jump()
	_handle_movement(delta)
	_track_fall()
	move_and_slide()
	_apply_fall_damage()
	if global_position.y < WORLD_FLOOR:
		_die()
	_keep_on_map()
	_face_movement_direction()
	visual.animate(Vector2(velocity.x, velocity.z).length(), is_on_floor(), delta)
	_move_camera(delta)
	_hit_wait = maxf(0.0, _hit_wait - delta)
	if build_mode:
		_update_ghost_target()
		_apply_ghost()
		_handle_orientation_keys(delta)
	elif Input.is_action_just_pressed("interact"):
		_hit()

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

## True when the player stands near a bonfire (the fire warms them up).
func _is_near_fire() -> bool:
	for node in get_tree().get_nodes_in_group("bonfire"):
		var fire := node as Node3D
		if fire != null and global_position.distance_to(fire.global_position) <= 4.0:
			return true
	return false

func _tick_survival(delta: float) -> void:
	# The verified tick (js/player/survival.ts): hunger, thirst, temperature,
	# radiation, starvation/dehydration damage and natural regen.
	var stats := _stats()
	var result := Survival.tick(stats, delta, {
		"sprinting": _is_sprinting,
		"near_fire": _is_near_fire(),
		"is_night": _is_night,
		"in_water": is_swimming(),
	})

	# The stamina rules come from the same port (js/player/stamina.ts).
	Stamina.update(stats, delta, {
		"want_sprint": _is_sprinting,
		"freezing": result["freezing"],
	})
	_apply_stats(stats)
	_warn_about(result["events"])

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
				GameEvents.show_message("You are thirsty. Press R to drink.")
			Survival.STATE_HUNGRY:
				GameEvents.show_message("You are hungry. Press F to eat.")
			Survival.STATE_DEHYDRATED, Survival.STATE_STARVING, Survival.STATE_CRITICAL:
				GameEvents.show_message("Find food and water now!")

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

func take_damage(amount: float, silent := false) -> void:
	if amount <= 0.0:
		return
	health = clampf(health - amount, 0.0, MAX_HEALTH)
	_push_stats()
	if not silent and health < 30.0 and health > 0.0:
		GameEvents.show_message("Low health! Press B to heal.")
	if health <= 0.0:
		_die()

func heal(amount: float) -> void:
	health = clampf(health + amount, 0.0, MAX_HEALTH)
	_push_stats()

func _die() -> void:
	GameEvents.show_message("You died. Respawning...")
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

func _track_fall() -> void:
	if not is_on_floor() and velocity.y < _fall_speed:
		_fall_speed = velocity.y

func _apply_fall_damage() -> void:
	if is_on_floor() and not _was_on_floor:
		if _fall_speed < -12.0:
			var dmg := (-_fall_speed - 12.0) * 8.0
			take_damage(dmg)
			GameEvents.show_message("Fall damage: %d." % int(dmg))
		_landing = clampf(-_fall_speed * 0.018, 0.0, 0.22)
		_fall_speed = 0.0
	_was_on_floor = is_on_floor()

func _use_heal() -> void:
	if health >= MAX_HEALTH and bleeding <= 0.0:
		GameEvents.show_message("Health already full.")
		return
	if Inventory.consume("medkit"):
		heal(50.0)
		GameEvents.show_message("Used First Aid Kit (+50 HP).")
	elif Inventory.consume("bandage"):
		bleeding = 0.0
		heal(25.0)
		GameEvents.show_message("Used Bandage (+25 HP).")
	else:
		GameEvents.show_message("No bandage or medkit. Find loot!")

func _eat_food() -> void:
	if hunger >= MAX_HUNGER:
		GameEvents.show_message("Not hungry.")
		return
	if Inventory.consume("food"):
		_apply_food("canned_food")
		GameEvents.show_message("Ate canned food.")
	else:
		GameEvents.show_message("No food. Search cans!")

func _drink_water() -> void:
	if thirst >= Config.MAX_THIRST:
		GameEvents.show_message("Not thirsty.")
		return
	if not Inventory.consume("water"):
		GameEvents.show_message("No water. Search bottles!")
		return
	_apply_food("water")
	GameEvents.show_message("Drank water.")

## What a food or drink restores comes from data/seed/consumables.json.
func _apply_food(item: String) -> void:
	var def := Items.get_food_def(item)
	hunger = clampf(hunger + float(def.get("hungerRestore", 0)), 0.0, MAX_HUNGER)
	thirst = clampf(thirst + float(def.get("thirstRestore", 0)), 0.0, Config.MAX_THIRST)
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
		GameEvents.show_message("The sea is too rough. Swim back!")

func _handle_jump() -> void:
	if Input.is_action_just_pressed("jump") and is_on_floor() and stamina >= Config.JUMP_DRAIN:
		velocity.y = JUMP_VELOCITY
		stamina -= Config.JUMP_DRAIN

func _handle_movement(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var wants_sprint := Input.is_action_pressed("sprint")
	if not wants_sprint:
		_sprint_locked = false
	elif stamina < Config.MINIMUM_SPRINT_STAMINA:
		_sprint_locked = true
	_is_sprinting = wants_sprint and not _sprint_locked and input_dir.length() > 0.1
	var speed := RUN_SPEED if _is_sprinting else WALK_SPEED
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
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
	_landing = move_toward(_landing, 0.0, delta * 0.8)
	var amount := clampf(speed / RUN_SPEED, 0.0, 1.0)
	var sway := Vector3(cos(_bob * 0.5) * 0.045, -absf(sin(_bob * 0.5)) * 0.065, 0) * amount
	var side := Input.get_axis("move_left", "move_right")
	camera.rotation.z = lerpf(camera.rotation.z, -side * 0.018, 0.12)
	if first_person:
		camera.position = sway - Vector3(0, _landing, 0)
	else:
		camera.position = _third_person_spot()

	_hand_swing = move_toward(_hand_swing, 0.0, delta * 2.8)
	var chop := sin(_hand_swing * PI)
	_hands.position = Vector3(0.30, -0.27, -0.52) - sway * 0.7 + Vector3(-0.14, 0.05, -0.16) * chop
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

func _handle_orientation_keys(delta: float) -> void:
	_build_turn += (1.0 if Input.is_action_pressed("upgrade_build") else 0.0) * delta * 2.5

# --- building ---

func _select_blueprint(index: int) -> void:
	if index < 0 or index >= BLUEPRINTS.size():
		return
	blueprint_index = index
	_refresh_ghost_mesh()
	var bp: Dictionary = BLUEPRINTS[blueprint_index]
	GameEvents.notify_build_tier(bp["name"])
	GameEvents.show_message("Selected: %s (%s)." % [bp["name"], _cost_text(bp["cost"])])
	_update_ghost_target()

func _cost_text(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for item in cost:
		parts.append("%d %s" % [cost[item], item])
	return ", ".join(parts)

func _can_afford(cost: Dictionary) -> bool:
	for item in cost:
		if not Inventory.has(item, cost[item]):
			return false
	return true

func _toggle_build_mode() -> void:
	build_mode = not build_mode
	_ghost.visible = build_mode
	if build_mode:
		_select_blueprint(blueprint_index)
	GameEvents.notify_build_mode(build_mode)

func _update_ghost_target() -> void:
	_ghost_valid = false
	var from := camera.global_position
	var to := from + -camera.global_transform.basis.z * BUILD_RANGE
	var query := PhysicsRayQueryParameters3D.create(from, to, BUILD_TARGET_CAMERA_LAYER)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result:
		var bp: Dictionary = BLUEPRINTS[blueprint_index]
		var size: Vector3 = bp["ghost"]
		var snapped := Vector3(
			floori(result.position.x / _grid) * _grid + _grid * 0.5,
			0.0,
			floori(result.position.z / _grid) * _grid + _grid * 0.5)
		snapped.y = result.position.y + float(bp["y_off"])
		_ghost_target = snapped
		_ghost_valid = true
		_ghost_affordable = _can_afford(bp["cost"])

func _apply_ghost() -> void:
	if not _ghost_valid:
		_ghost.visible = false
		return
	_ghost.visible = true
	_ghost.global_position = _ghost_target
	_ghost.rotation = Vector3(0, _build_turn, 0)
	if _ghost_affordable:
		_target_material.albedo_color = Color(0.3, 0.9, 0.4, 0.35)
	else:
		_target_material.albedo_color = Color(0.9, 0.25, 0.25, 0.35)

func _place_blueprint() -> void:
	if not _ghost_valid:
		return
	var bp: Dictionary = BLUEPRINTS[blueprint_index]
	var cost: Dictionary = bp["cost"]
	if not _can_afford(cost):
		GameEvents.show_message("Need %s." % _cost_text(cost))
		return
	for item in cost:
		Inventory.consume(item, cost[item])
	var parent := get_tree().current_scene if get_tree().current_scene else get_tree().root
	match bp["name"]:
		"Wall":
			var building := BUILDING_SCENE.instantiate()
			building.position = _ghost_target
			building.rotation.y = _build_turn
			parent.add_child(building)
		"Tent":
			var tent := TENT_SCENE.instantiate()
			tent.position = _ghost_target
			tent.rotation.y = _build_turn
			parent.add_child(tent)
		"Bonfire":
			var fire := BONFIRE_SCENE.instantiate()
			fire.position = _ghost_target
			fire.rotation.y = _build_turn
			parent.add_child(fire)
	GameEvents.show_message("%s placed." % bp["name"])

# --- interact / gather ---

## Swings the tool at whatever is in front of the eyes.
func _hit() -> void:
	if _hit_wait > 0.0:
		return
	_hit_wait = HIT_COOLDOWN
	_hand_swing = 1.0
	visual.chop()
	var from := camera.global_position
	# In third person the camera stands further back than the eyes.
	var reach := INTERACT_RANGE + from.distance_to(camera_pivot.global_position)
	var to := from + -camera.global_transform.basis.z * reach
	var query := PhysicsRayQueryParameters3D.create(from, to, INTERACT_MASK)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return
	var collider: Object = result.collider
	if collider.has_method("gather"):
		_gather_from(collider)
	elif collider.has_method("upgrade"):
		collider.upgrade()

func _gather_from(node: Object) -> void:
	var tool: String = node.best_tool()
	var drops: Dictionary = node.gather(2 if not tool.is_empty() and Inventory.has(tool) else 1)
	if drops.is_empty():
		return
	stamina = maxf(0.0, stamina - Config.GATHER_DRAIN)
	var gained: PackedStringArray = []
	for item in drops:
		if Inventory.add(item, int(drops[item])):
			gained.append("+%d %s" % [int(drops[item]), Items.display_name(item)])
	if not gained.is_empty():
		GameEvents.show_message("   ".join(gained))
