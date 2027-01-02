extends Node3D
## Building with the plan, placing crafted things, and working on a house with
## the hammer: upgrade or repair, take down (twice). What the player holds
## decides what this does (see Player.sync_hand).

const RANGE := 9.0
const REACH := 5.0
const AIM := 1.9  # how far a slot may be from the line of sight
const DEMOLISH_WINDOW := 2.5

## Things from the bag (or paid with wood) that stand anywhere on the ground.
const FREE := {
	"tent": {"kind": "Tent", "cost": {"wood": 50}, "size": Vector3(3.2, 2.4, 3.6)},
	"campfire": {"kind": "Bonfire", "cost": {"campfire": 1}, "back": {"wood": 50}, "size": Vector3(1.6, 0.7, 1.6)},
	"wooden_box": {"kind": "Box", "cost": {"wooden_box": 1}, "size": Vector3(1.28, 0.95, 0.88)},
	"furnace": {"kind": "furnace", "cost": {"furnace": 1}, "size": Vector3(1.2, 1.4, 1.2)},
	"workbench": {"kind": "workbench", "cost": {"workbench": 1}, "size": Vector3(1.9, 1.9, 0.9)},
	"workbench2": {"kind": "workbench2", "cost": {"workbench2": 1}, "size": Vector3(1.9, 1.9, 0.9)},
	"research_table": {"kind": "research_table", "cost": {"research_table": 1}, "size": Vector3(1.6, 1.4, 0.8)},
	"bed": {"kind": "bed", "cost": {"bed": 1}, "size": Vector3(1.1, 0.8, 2.1)},
	"shelf": {"kind": "shelf", "cost": {"shelf": 1}, "size": Vector3(1.6, 1.9, 0.45)},
	"lantern": {"kind": "lantern", "cost": {"lantern": 1}, "size": Vector3(0.3, 0.5, 0.3)},
	"rug": {"kind": "rug", "cost": {"rug": 1}, "size": Vector3(1.8, 0.08, 1.2)},
	"high_fence": {"kind": "high_fence", "cost": {"high_fence": 1}, "size": Vector3(5.8, 4.4, 0.6)},
	"fence_gate": {"kind": "fence_gate", "cost": {"fence_gate": 1}, "size": Vector3(4.0, 4.4, 0.6)},
}
## The pieces on the wheel: the house, then the tent.
const BAR := ["foundation", "corner", "wall", "half", "window", "bars", "door", "garage", "floor", "corner_floor", "slant", "stairs", "roof",
		"cupboard", "tent"]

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
	return FREE[id]["cost"] if FREE.has(id) else BuildRules.PIECES[id]["cost"]


static func name_of(id: String) -> String:
	return Texts.item(id) if FREE.has(id) else BuildRules.PIECES[id]["name"]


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
	if FREE.has(id):
		var mesh := BoxMesh.new()
		mesh.size = FREE[id]["size"]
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
	if FREE.has(selected):
		_plan_free(hit)
	elif selected in BuildRules.GROUND:
		_plan_foundation(hit)
	else:
		_plan_piece()
	var can_pay: bool = player.can_afford(cost_of(selected))
	_ghost.visible = not plan.is_empty()
	if not plan.is_empty():
		_ghost.global_transform = plan["at"]
		if not can_pay:
			reason = "تحتاج %s" % Texts.cost(cost_of(selected))
	var ok := not plan.is_empty() and reason.is_empty()
	_ghost_material.albedo_color = Color(0.30, 0.95, 0.45, 0.45) if ok else Color(0.95, 0.30, 0.25, 0.45)
	GameEvents.notify_build_hint(("المكان مناسب، اضغط «ضع»" if Controls.touch else "المكان مناسب — انقر للبناء") if ok else reason, ok)


func _plan_free(hit: Dictionary) -> void:
	if hit.is_empty() or hit["normal"].y < 0.7:
		reason = "انظر إلى أرض قريبة"
		return
	var size: Vector3 = FREE[selected]["size"]
	var spot: Vector3 = hit["position"]
	plan = {"spot": spot, "at": Transform3D(Basis(Vector3.UP, _angle()), spot + Vector3(0, size.y * 0.5, 0))}
	if spot.y < 0.3:
		reason = "لا يمكن البناء في الماء"
		return
	reason = world.reserved_reason(Vector2(spot.x, spot.z))
	if reason.is_empty() and _is_taken(spot, size):
		reason = "المكان مشغول"


## Would a thing of this size stand inside a wall, a tree or another thing?
## The ground itself does not count, nor what is lower than a hand.
func _is_taken(spot: Vector3, size: Vector3) -> bool:
	var box := BoxShape3D.new()
	# A little smaller than the thing, so that neighbours may touch; long
	# fences also overlap at their ends and corners.
	box.size = Vector3(maxf(size.x - (0.8 if size.x > 3.5 else 0.15), 0.1), maxf(size.y - 0.2, 0.2), maxf(size.z - 0.15, 0.1))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis(Vector3.UP, _angle()), spot + Vector3(0, 0.2 + box.size.y * 0.5, 0))
	query.collision_mask = 1 | 4 | 16
	var skip: Array[RID] = [player.get_rid()]
	for ground: CollisionObject3D in world.terrain.find_children("*", "StaticBody3D", true, false):
		skip.append(ground.get_rid())
	query.exclude = skip
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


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
	var e := BuildRules.entry(selected, cell, 0, _side() if selected == "corner" else 0, base)
	plan = {"entry": e, "at": BuildRules.transform_of(e)}
	if not world.rules.is_allowed(e):
		reason = "يوجد أساس هنا"
	elif low < 0.4:
		reason = "لا يمكن البناء في الماء"
	elif high > base - 0.02 or low < base - 2.4:
		reason = "الأرض هنا مائلة أو مرتفعة"
	else:
		reason = world.blocked_reason(cell)


func _side() -> int:
	return posmod(roundi(player.rotation.y / (PI * 0.5)) + _turn, 4)


## Of all free slots, the one closest to the line of sight.
func _plan_piece() -> void:
	var camera: Camera3D = player.camera
	var from := camera.global_position
	var forward := -camera.global_basis.z
	var side := _side()
	var best := AIM
	var lift := Vector3(0, 0.0 if selected in ["floor", "corner_floor"] else (0.6 if selected == "half" else 1.2), 0)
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
			"corner_floor": "الأرضية المثلثة تحتاج جدارًا تحتها", "slant": "الجدار المائل يحتاج أساسًا مثلثًا",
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
	if FREE.has(what):
		world.add_structure(FREE[what]["kind"], here["spot"], _angle())
	else:
		world.add_piece(here["entry"])
	Sfx.play("place")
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
	if piece == null or not piece.has_method("set_tier"):
		return false
	if not player.take_in_hand("hammer"):
		GameEvents.show_message("تحتاج مطرقة. اضغط %s واصنعها — 100 خشب" % Controls.hint("craft_menu"))
		return false
	var repairing: bool = piece.health < piece.max_health
	var goal: String = piece.tier if repairing else BuildRules.next_tier(piece.tier)
	if goal.is_empty():
		GameEvents.show_message("هذا أقوى مستوى")
		return false
	var cost := BuildRules.repair_cost(piece.tier) if repairing else BuildRules.tier_cost(goal)
	if not player.can_afford(cost):
		GameEvents.show_message("تحتاج %s" % Texts.cost(cost))
		return false
	for item in cost:
		Inventory.consume(item, cost[item])
	piece.set_tier(goal)
	player.swing()
	GameEvents.show_message("تم الإصلاح" if repairing else "تمت الترقية إلى %s" % Texts.TIERS[goal])
	return true


## Turns a roof, the stairs or the cupboard that stands already.
func turn_target() -> bool:
	var piece := target()
	if piece == null or not piece.has_method("can_turn") or not piece.can_turn() or not player.take_in_hand("hammer"):
		return false
	piece.turn()
	player.swing()
	return true


## The first press asks, the second one does it. Half of the wood comes back,
## and all of it in the first ten minutes.
func demolish() -> bool:
	var node := target()
	if node == null:
		return false
	if not player.take_in_hand("hammer"):
		GameEvents.show_message("تحتاج مطرقة للهدم")
		return false
	if not node.has_meta("structure"):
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
		GameEvents.show_message("اضغط %s مرة ثانية للهدم" % Controls.hint("demolish"))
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
			back[item] = cost[item] if node.is_fresh() else cost[item] / 2
		if node.has_door:
			back[node.door_item()] = 1
		return back
	for id in FREE:
		if FREE[id]["kind"] == node.get_meta("structure", ""):
			if FREE[id].has("back"):
				return FREE[id]["back"]
			var cost: Dictionary = FREE[id]["cost"]
			for item in cost:
				back[item] = maxi(1, cost[item] / 2)
	return back
