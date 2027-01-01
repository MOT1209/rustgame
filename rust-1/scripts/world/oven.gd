extends StaticBody3D
## Something that works while the player is away: campfire, furnace, recycler.
## The rules are in scripts/core/oven_rules.gd.

var kind := "furnace"
var storage := SlotInventory.new(6, GameItems.registry())
var state := OvenRules.start()

var _light: OmniLight3D
var _flames: Node3D
var _time := 0.0


func is_lit() -> bool:
	return state["lit"]


func title() -> String:
	return {"campfire": "نار المخيم", "furnace": "الفرن", "recycler": "آلة التفكيك"}[kind]


func prompt() -> String:
	return "فتح " + title()


func interact() -> void:
	GameEvents.open_storage(self)


## Switches it on or off. False when there is nothing to burn or to take apart.
func toggle() -> bool:
	if not state["lit"] and not OvenRules.can_light(storage, state, kind):
		return false
	state["lit"] = not state["lit"]
	GameEvents.notify_storage(self)
	return true


func _process(delta: float) -> void:
	_time += delta
	if state["lit"] and OvenRules.advance(storage, state, kind, delta):
		GameEvents.notify_storage(self)
	if _light:
		_light.light_energy = (2.0 + 0.5 * sin(_time * 9.0) + 0.25 * sin(_time * 23.0)) if state["lit"] else 0.0
		_light.visible = state["lit"]
	if _flames:
		_flames.visible = state["lit"]
		_flames.scale = Vector3(1, 1.0 + 0.12 * sin(_time * 11.0), 1)


func save_data() -> Dictionary:
	return {"items": storage.to_array(), "lit": state["lit"], "fuel": state["fuel"]}


func load_data(data: Dictionary) -> void:
	if data.has("lit"):
		state = {"lit": data["lit"] == true, "fuel": float(data.get("fuel", 0.0)), "work": 0.0}
