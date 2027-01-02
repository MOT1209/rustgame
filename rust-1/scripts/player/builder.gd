extends Node3D
## Building with the plan, placing crafted things, and working on a house with
## the hammer: upgrade or repair, take down (twice). What the player holds
## decides what this does (see Player.sync_hand).

const RANGE := 9.0
const REACH := 5.0
const AIM := 1.9  # how far a slot may be from the line of sight
const DEMOLISH_WINDOW := 2.5
const FENCE_SNAP := 1.6  # how close to the end of a fence the next one joins it
const FIXTURE_REPAIR := {"wood": 20}

## The pieces on the wheel: the house, then the tent.
const BAR := ["foundation", "wall", "window", "door", "floor", "stairs", "roof", "cupboard", "tent"]

var active := false
var selected := "wall"
## The placeable thing under the crosshair right now ({} = none).
var plan: Dictionary = {}
var reason := ""

var wheel := BuildWheel.new()

var _ghost: MeshInstance3D
var _ghost_material := StandardMaterial3D.new()
var _turn := 0
var _from_bag := false
var _target: Node3D
var _demolish_wait := 0.0

@onready var player: CharacterBody3D = get_parent()
@onready var world: Node3D = player.get_parent()


func _ready() -> void:
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost = MeshInstance3D.new()
	_ghost.top_level = true
	_ghost.visible = false
	_ghost.material_override = _ghost_material
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ghost)
	add_child(wheel)


func _physics_process(delta: float) -> void:
	_demolish_wait = maxf(0.0, _demolish_wait - delta)
	if active:
		_update_plan()
	_update_target()


# --- choosing ---

static func cost_of(id: String) -> Dictionary:
	return Fixtures.cost_of(id) if Fixtures.ALL.has(id) else BuildRules.PIECES[id]["cost"]


static func name_of(id: String) -> String:
	return Texts.item(id) if Fixtures.ALL.has(id) else TranslationServer.translate(BuildRules.PIECES[id]["name"])


func start(id: String, from_bag := false) -> void:
	active = true
	_from_bag = from_bag
	select(id)
	GameEvents.notify_build_mode(not from_bag)


func stop() -> void:
	active = false
	wheel.close()
	plan = {}
	_ghost.visible = false
	GameEvents.notify_build_mode(false)
	GameEvents.notify_build_hint("", true)


func select(id: String) -> void:
	selected = id
	if Fixtures.ALL.has(id):
		var mesh := BoxMesh.new()
		mesh.size = Fixtures.ALL[id]["size"]
		_ghost.mesh = mesh
	else:
		_ghost.mesh = BuildingModels.mesh(id, "Wood")
	GameEvents.notify_build_tier(id)


func open_wheel() -> void:
	if active and not _from_bag:
		wheel.open(BAR, selected)


## Closes the wheel and takes the piece it points at.
func close_wheel() -> void:
	if wheel.visible:
		wheel.close()
		if not wheel.piece().is_empty():
			select(wheel.piece())


func turn() -> void:
	_turn = (_turn + 1) % 4


# --- finding the place ---

func _ray(reach: float) -> Dictionary:
	var camera: Camera3D = player.camera
	var from := camera.global_position
	reach += from.distance_to(player.camera_pivot.global_position)
	var query := PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * reach, player.INTERACT_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _update_plan() -> void:
	plan = {}
	reason = ""
	var hit := _ray(RANGE)
	if Fixtures.ALL.has(selected):
		_plan_free(hit)
	elif selected == "foundation":
		_plan_foundation(hit)
	else:
		_plan_piece()
	var can_pay: bool = player.can_afford(cost_of(selected))
	_ghost.visible = not plan.is_empty()
	if not plan.is_empty():
		_ghost.global_transform = plan["at"]
		if not can_pay:
			reason = tr("تحتاج %s") % Texts.cost(cost_of(selected))
	var ok := not plan.is_empty() and reason.is_empty()
	_ghost_material.albedo_color = Color(0.30, 0.95, 0.45, 0.45) if ok else Color(0.95, 0.30, 0.25, 0.45)
	GameEvents.notify_build_hint(("المكان مناسب، اضغط «ضع»" if Controls.touch else "المكان مناسب — انقر للبناء") if ok else reason, ok)


func _plan_free(hit: Dictionary) -> void:
	var at_fence: bool = Fixtures.ALL[selected].get("fence", false) and hit.get("collider") is Fixture and hit["collider"].def.get("fence", false)
	if at_fence:  # looking at a fence continues it
		hit["normal"] = Vector3.UP
		hit["position"].y = world.terrain.height_at(hit["position"].x, hit["position"].z)
	if hit.is_empty() or hit["normal"].y < 0.7:
		reason = "انظر إلى أرض قريبة"
		return
	var size: Vector3 = Fixtures.ALL[selected]["size"]
	var spot: Vector3 = hit["position"]
	var angle := _angle()
	if Fixtures.ALL[selected].get("fence", false):
		var joined := _join_fence(spot, size.x)
		if not joined.is_empty():
			spot = joined["spot"]
			angle = joined["angle"]
	if Fixtures.ALL[selected].get("over_water", false):
		spot.y = maxf(spot.y, 0.05)
	elif spot.y < 0.3:
		reason = "لا يمكن البناء في الماء"
	if reason.is_empty():
		reason = world.reserved_reason(Vector2(spot.x, spot.z))
	if reason.is_empty() and _is_taken(spot, angle, size):
		reason = "المكان مشغول"
	plan = {"spot": spot, "angle": angle, "at": Transform3D(Basis(Vector3.UP, angle), spot + Vector3(0, size.y * 0.5, 0))}


## Would the thing stand inside a wall, a tree, a creature or another thing?
func _is_taken(spot: Vector3, angle: float, size: Vector3) -> bool:
	# Fences meet at their ends, so a fence may reach a little into the next.
	var fence: bool = Fixtures.ALL[selected].get("fence", false)
	var box := BoxShape3D.new()
	box.size = Vector3(size.x - (0.6 if fence else 0.3), size.y, maxf(0.1, size.z - 0.3))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	# Lifted a little, so that uneven ground does not count.
	query.transform = Transform3D(Basis(Vector3.UP, angle), spot + Vector3(0, size.y * 0.5 + 0.2, 0))
	query.collision_mask = 1 | 4 | Creature.LAYER
	var ground: Array[RID] = [player.get_rid()]
	for body: CollisionObject3D in world.terrain.find_children("*", "StaticBody3D", true, false):
		ground.append(body.get_rid())
	query.exclude = ground
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## A palisade joins the free end of the nearest one: in line, or around the corner with R.
func _join_fence(spot: Vector3, wide: float) -> Dictionary:
	var best := {}
	var nearest := FENCE_SNAP
	for node: Node3D in world.structures():
		if not node is Fixture or not node.def.get("fence", false):
			continue
		var angle := node.rotation.y + _turn * PI * 0.5
		var along := Basis(Vector3.UP, angle).x
		for end in [-1.0, 1.0]:
			var corner: Vector3 = node.position + node.basis.x * end * node.def["size"].x * 0.5
			for side in [-1.0, 1.0]:
				var middle: Vector3 = corner + along * side * wide * 0.5
				if middle.distance_to(node.position) < wide * 0.6:
					continue  # inside the other one
				var away := Vector2(middle.x - spot.x, middle.z - spot.z).length()
				if away < nearest:
					nearest = away
					middle.y = world.terrain.height_at(middle.x, middle.z)
					best = {"spot": middle, "angle": angle}
	return best


## Free things turn with the player, plus the R key.
func _angle() -> float:
	return player.rotation.y + _turn * PI * 0.5


func _plan_foundation(hit: Dictionary) -> void:
	if hit.is_empty():
		reason = "انظر إلى أرض قريبة"
		return
	var at: Vector3 = hit["position"]
	var cell := Vector2i(roundi(at.x / BuildRules.CELL), roundi(at.z / BuildRules.CELL))
	var low := INF
	var high := -INF
	for x in [-1.5, 0.0, 1.5]:
		for z in [-1.5, 0.0, 1.5]:
			var h: float = world.terrain.height_at(cell.x * 3.0 + x, cell.y * 3.0 + z)
			low = minf(low, h)
			high = maxf(high, h)
	var base: float = world.rules.neighbour_base(cell)
	if is_nan(base):
		base = high + 0.18
	var e := BuildRules.entry("foundation", cell, 0, 0, base)
	plan = {"entry": e, "at": BuildRules.transform_of(e)}
	if not world.rules.is_allowed(e):
		reason = "يوجد أساس هنا"
	elif low < 0.4:
		reason = "لا يمكن البناء في الماء"
	elif high > base - 0.02 or low < base - 2.4:
		reason = "الأرض هنا مائلة أو مرتفعة"
	else:
		reason = world.blocked_reason(cell)


## Of all free slots, the one closest to the line of sight.
func _plan_piece() -> void:
	var camera: Camera3D = player.camera
	var from := camera.global_position
	var forward := -camera.global_basis.z
	var side := (roundi(player.rotation.y / (PI * 0.5)) + _turn) % 4
	side = (side + 4) % 4
	var best := AIM
	var lift := Vector3(0, 0.0 if selected == "floor" else 1.2, 0)
	# A wall stands half a cell away from the middle of its cell.
	var spare := BuildRules.CELL * 0.5
	var near := func(cell: Vector2i, level: int, base: float) -> bool:
		var middle := Vector3(cell.x * BuildRules.CELL, base + level * BuildRules.LEVEL, cell.y * BuildRules.CELL) + lift
		var along := (middle - from).dot(forward)
		return along > -spare and along < RANGE + 2.0 + spare \
				and middle.distance_to(from + forward * along) < AIM + spare
	for e in world.rules.options(selected, side, near):
		var at := BuildRules.transform_of(e)
		var middle := at.origin + lift
		var along := (middle - from).dot(forward)
		if along < 0.3 or along > RANGE + 2.0:
			continue
		var off := middle.distance_to(from + forward * along) + along * 0.05
		if off < best:
			best = off
			plan = {"entry": e, "at": at}
	if plan.is_empty():
		reason = {
			"floor": "الأرضية تحتاج جدارًا تحتها", "roof": "السقف يحتاج جدارًا تحته",
			"stairs": "الدرج يحتاج أساسًا بلا أرضية فوقه", "cupboard": "الخزانة تحتاج أساسًا أو أرضية",
		}.get(selected, "الجدار يحتاج أساسًا أو أرضية")


func place() -> bool:
	_update_plan()
	if plan.is_empty() or not reason.is_empty():
		if not reason.is_empty():
			GameEvents.show_message(reason)
		return false
	var here := plan  # paying may empty the hand, which ends the building
	var what := selected
	var cost := cost_of(what)
	for item in cost:
		Inventory.consume(item, cost[item])
	if Fixtures.ALL.has(what):
		world.add_structure(Fixtures.ALL[what]["kind"], here["spot"], here["angle"])
		GameEvents.notify_deed("place:" + what)
	else:
		world.add_piece(here["entry"])
		GameEvents.notify_deed("build:" + what)
	Sound.play("build")
	player.swing()
	return true


# --- working on what stands ---

## The house piece or object behind a collider, or null.
static func owner_of(collider: Object) -> Node3D:
	if collider == null:
		return null
	if collider.has_meta("piece"):
		return collider.get_meta("piece")
	return collider if collider.has_meta("structure") or collider.has_method("prompt") else null


func target() -> Node3D:
	return _target if is_instance_valid(_target) else null


func _update_target() -> void:
	var hit := _ray(REACH)
	var found: Node3D = null if hit.is_empty() or active else owner_of(hit["collider"])
	if found != _target:
		_demolish_wait = 0.0
	_target = found
	GameEvents.notify_target(found, Inventory.has("hammer"))


func upgrade() -> bool:
	var piece := target()
	if piece is Fixture:
		return _repair(piece)
	if piece == null or not piece.has_method("set_tier"):
		return false
	if not player.take_in_hand("hammer"):
		GameEvents.show_message(tr("تحتاج مطرقة. اضغط %s واصنعها — 100 خشب") % Controls.hint("craft_menu"))
		return false
	var repairing: bool = piece.health < piece.max_health
	var goal: String = piece.tier if repairing else BuildRules.next_tier(piece.tier)
	if goal.is_empty():
		GameEvents.show_message("هذا أقوى مستوى")
		return false
	var cost := BuildRules.repair_cost(piece.tier) if repairing else BuildRules.tier_cost(goal)
	if not player.can_afford(cost):
		GameEvents.show_message(tr("تحتاج %s") % Texts.cost(cost))
		return false
	for item in cost:
		Inventory.consume(item, cost[item])
	piece.set_tier(goal)
	if not repairing:
		GameEvents.notify_deed("upgrade:" + goal)
	player.swing()
	Sound.play("build")
	GameEvents.show_message("تم الإصلاح" if repairing else tr("تمت الترقية إلى %s") % tr(Texts.TIERS[goal]))
	return true


func _repair(thing: Fixture) -> bool:
	if thing.health >= thing.max_health:
		return false
	if not player.take_in_hand("hammer"):
		GameEvents.show_message(tr("تحتاج مطرقة. اضغط %s واصنعها — 100 خشب") % Controls.hint("craft_menu"))
		return false
	if not player.can_afford(FIXTURE_REPAIR):
		GameEvents.show_message(tr("تحتاج %s") % Texts.cost(FIXTURE_REPAIR))
		return false
	for item in FIXTURE_REPAIR:
		Inventory.consume(item, FIXTURE_REPAIR[item])
	thing.repair()
	player.swing()
	Sound.play("build")
	GameEvents.show_message("تم الإصلاح")
	return true


## The first press asks, the second one does it. Half of the wood comes back.
func demolish() -> bool:
	var node := target()
	if node == null or not node.has_meta("structure") or node.get_meta("structure") == "Bag":
		return false
	if not player.take_in_hand("hammer"):
		GameEvents.show_message("تحتاج مطرقة للهدم")
		return false
	if node.get("storage") != null and not node.storage.items.is_empty():
		GameEvents.show_message("أفرغه من الأغراض أولًا")
		return false
	var back := _refund(node)
	for item in back:
		if item != "wood" and Inventory.room_for(item) < back[item]:
			GameEvents.show_message("الحقيبة ممتلئة!")
			return false
	if _demolish_wait <= 0.0:
		_demolish_wait = DEMOLISH_WINDOW
		GameEvents.show_message(tr("اضغط %s مرة ثانية للهدم") % Controls.hint("demolish"))
		return false
	_demolish_wait = 0.0
	player.swing()
	for item in back:
		Inventory.add_up_to(item, back[item])
	if node.has_method("piece_id"):
		world.remove_piece(node)
	else:
		node.queue_free()
	return true


## What taking this down gives back.
func _refund(node: Node3D) -> Dictionary:
	var back := {}
	if node.has_method("piece_id"):
		var cost: Dictionary = BuildRules.PIECES[node.piece_id()]["cost"]
		for item in cost:
			back[item] = cost[item] / 2
		if node.has_door:
			back["wooden_door"] = 1
		return back
	var item := Fixtures.item_of(node.get_meta("structure"))
	if not item.is_empty():
		var cost := Fixtures.cost_of(item)
		for id in cost:
			back[id] = maxi(1, cost[id] / 2)
	return back
