extends Node
## Watches what the player has reached and shows the next goal.

signal changed

var step := 0
var kills := 0
var _home := false
var _seen := {"green": false, "blue": false}
var _wait := 0.0

@onready var world: Node3D = get_parent()


func _ready() -> void:
	GameEvents.hit_landed.connect(func(killed: bool) -> void: kills += int(killed))


func text() -> String:
	return QuestList.GOALS[step][0] if step < QuestList.GOALS.size() else ""


## Where to go, or Vector3.INF.
func target() -> Vector3:
	var place: String = QuestList.GOALS[step][1] if step < QuestList.GOALS.size() else ""
	return world.places[place].global_position if world.places.has(place) else Vector3.INF


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or step >= QuestList.GOALS.size():
		return
	_wait = 0.5
	if QuestList.is_done(step, facts()):
		step += 1
		Sfx.play("win")
		GameEvents.show_message("أحسنت! " + (text() if not text().is_empty() else "أكملت كل المهمات. الجزيرة لك!"))
		changed.emit()


func facts() -> Dictionary:
	var kinds := {}
	var pieces := {}
	for node in world.structures():
		kinds[node.get_meta("structure")] = true
		if node.has_method("piece_id"):
			pieces[node.piece_id()] = pieces.get(node.piece_id(), 0) + 1
	_home = _home or world.player.has_bed
	_seen["green"] = _seen["green"] or Inventory.has("green_card")
	_seen["blue"] = _seen["blue"] or Inventory.has("blue_card")
	return {"wood": Inventory.count("wood"), "stone": Inventory.count("stone"), "frag": Inventory.count("frag"), "hqm": Inventory.count("hqm"),
			"hand": world.player.hand(), "kinds": kinds, "pieces": pieces, "home": _home, "kills": kills,
			"worn": Inventory.wear.items.size(), "green": _seen["green"], "blue": _seen["blue"]}


func save_data() -> Dictionary:
	return {"step": step, "kills": kills, "green": _seen["green"], "blue": _seen["blue"]}


func load_data(data: Variant) -> void:
	if data is Dictionary:
		step = clampi(int(data.get("step", 0)), 0, QuestList.GOALS.size())
		kills = int(data.get("kills", 0))
		for card in _seen:
			_seen[card] = data.get(card, false) == true
	changed.emit()
