class_name Fixture
extends StaticBody3D
## A thing that was placed: a fire, a box, a bench, a fence. What it can do is
## written in Fixtures.ALL; bed, gate and spikes add a little script.

const Items := preload("res://scripts/core/items.gd")
const LIGHT_REACH := 11.0
const FIRST_FUEL := 240.0  # seconds a new fire burns by itself
const WOOD_BURNS := 8.0  # seconds: a whole night takes 40
const KINDLING := 20  # the wood that one press puts into a cold fire

var id := ""
var def: Dictionary = {}
var health := 1.0
var max_health := 1.0
## Only for those with slots.
var storage: SlotInventory
## Only for those that make something.
var processor: Processor
var world: Node3D
## Seconds until a fire needs the next piece of wood.
var fuel := FIRST_FUEL

var _light: OmniLight3D
var _flames: Array[Node] = []
var _time := 0.0


func setup(item: String, in_world: Node3D) -> void:
	id = item
	world = in_world
	def = Fixtures.ALL[item]
	max_health = def["health"]
	health = max_health
	if def.has("slots"):
		storage = SlotInventory.new(def["slots"], Items.registry())
	if def.has("makes"):
		processor = Processor.new(storage, def["makes"])


func _ready() -> void:
	collision_layer = 5  # world + building
	collision_mask = 0
	_build()
	if def.has("fire") or def.has("glow"):
		_add_light()
	if def.has("fire"):
		add_to_group("bonfire")


## The model and what is solid.
func _build() -> void:
	var model := ItemModels.node(id)
	add_child(model)
	if def.get("walkable", false):
		Solids.from_model(self, model)
		return
	var size: Vector3 = def["size"]
	_add_box(self, Vector3(0, size.y * 0.5, 0), size)


func _add_box(body: Node3D, at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)


func _add_light() -> void:
	_light = OmniLight3D.new()
	_light.name = "FireLight"
	_light.position = Vector3(0, 1.2, -1.2 if def.has("glow") else 0.0)
	_light.light_color = Color(1.0, 0.62, 0.30)
	_light.omni_range = LIGHT_REACH
	add_child(_light)
	_flames = find_children("Flame*", "", true, false)


func _process(delta: float) -> void:
	_time += delta
	if def.has("fire"):
		_burn(delta)
	if processor != null and is_lit():
		processor.tick(delta, world.weather.raining)
	if _light != null:
		var on: bool = is_lit() if def.has("fire") else not processor.current.is_empty()
		_light.visible = on
		_light.light_energy = 2.0 + 0.5 * sin(_time * 9.0) + 0.25 * sin(_time * 23.0)
		for i in _flames.size():
			_flames[i].visible = on
			_flames[i].scale = Vector3(1, 1.0 + 0.16 * sin(_time * 11.0 + i), 1)
	if def.has("heals") and is_lit() and _distance_to_player() <= def["heals"][0] and not world.player.is_starving():
		world.player.heal(def["heals"][1] * delta)


## Everything but a fire without wood.
func is_lit() -> bool:
	return not def.has("fire") or fuel > 0.0


## Cold fires leave the group: they neither warm nor keep the wolves away.
func _burn(delta: float) -> void:
	if fuel > 0.0:
		fuel -= delta
	while fuel <= 0.0 and storage.remove("wood", 1) > 0:
		fuel += WOOD_BURNS
	if is_lit() != is_in_group("bonfire"):
		if is_lit():
			add_to_group("bonfire")
		else:
			fuel = 0.0
			remove_from_group("bonfire")
			if _distance_to_player() < LIGHT_REACH:
				GameEvents.show_message(tr("انطفأت النار! ضع فيها خشبًا"))


## One press puts wood from the bag into a cold fire.
func _light_again() -> bool:
	if is_lit() or not Inventory.has("wood"):
		return false
	var wood := mini(KINDLING, mini(Inventory.count("wood"), storage.room_for("wood")))
	if wood <= 0:
		return false
	Inventory.consume("wood", wood)
	storage.add("wood", wood)
	Sound.play("click")
	return true


func _distance_to_player() -> float:
	return global_position.distance_to(world.player.global_position)


# --- using it ---

func title() -> String:
	return Texts.item(id)


## The text at the crosshair ("" = nothing to interact with).
func prompt() -> String:
	if not is_lit() and Inventory.has("wood"):
		return tr("أشعلها بالخشب")
	if def.has("fire"):
		var left := ceili((maxf(fuel, 0.0) + storage.count("wood") * WOOD_BURNS) / 60.0)
		return tr("افتح: %s") % title() + " — " + (tr("تشتعل %d د") % left if left > 0 else tr("منطفئة"))
	if storage != null:
		return tr("افتح: %s") % title()
	if def.get("use", "") == "craft":
		return tr("اصنع هنا")
	if def.has("ladder"):
		return tr("انزل") if _is_up() else tr("اصعد")
	return ""


func interact() -> void:
	if _light_again():
		return
	if storage != null:
		GameEvents.open_storage(self)
	elif def.get("use", "") == "craft":
		world.menu.open("craft")
	elif def.has("ladder"):
		_climb()


func _is_up() -> bool:
	return world.player.global_position.y > global_position.y + def["size"].y * 0.4


func _climb() -> void:
	var to := to_global(Vector3(0, 4.45, 0.6))
	if _is_up():
		to = to_global(def["ladder"] + Vector3(0, 0.1, 0.9))
		to.y = maxf(to.y, world.terrain.height_at(to.x, to.z) + 0.1)
	world.player.global_position = to
	world.player.velocity = Vector3.ZERO


# --- damage ---

func take_damage(amount: float) -> void:
	health -= amount
	Sound.play_at("break" if health <= 0.0 else "chop", global_position)
	if health <= 0.0:
		_scatter()
		queue_free()


## What was inside stays on the ground in a bag.
func _scatter() -> void:
	if storage != null and not storage.items.is_empty():
		world.add_structure("Bag", position, rotation.y, {"items": storage.to_array()})


func repair() -> void:
	health = max_health


# --- saving ---

func save_data() -> Dictionary:
	var data := {"health": health}
	if storage != null:
		data["items"] = storage.to_array()
	if processor != null:
		data["elapsed"] = processor.elapsed
	if def.has("fire"):
		data["fuel"] = fuel
	return data


func load_data(saved: Dictionary) -> void:
	health = clampf(float(saved.get("health", max_health)), 1.0, max_health)
	fuel = clampf(float(saved.get("fuel", FIRST_FUEL)), 0.0, FIRST_FUEL)
	if storage != null and saved.get("items") is Array:
		storage.load_array(saved["items"])
	if processor != null:
		processor.tick(0.0)
		processor.elapsed = maxf(0.0, float(saved.get("elapsed", 0.0)))
