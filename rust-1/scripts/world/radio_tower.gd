extends StaticBody3D
## The goal of the game: three parts bring the radio back to life.

var world: Node3D
var _lamp: OmniLight3D
var _time := 0.0


func _ready() -> void:
	collision_layer = 5
	collision_mask = 0
	var model := LandmarkModels.radio_tower()
	add_child(model)
	Solids.from_model(self, model)
	_lamp = OmniLight3D.new()
	_lamp.position.y = 16.0
	_lamp.light_color = Color(1.0, 0.25, 0.2)
	_lamp.omni_range = 30.0
	add_child(_lamp)


func _process(delta: float) -> void:
	_time += delta
	_lamp.light_energy = 3.0 if world.story.journal.won and fmod(_time, 1.6) < 0.8 else 0.0


func prompt() -> String:
	var journal: Journal = world.story.journal
	if journal.won:
		return ""
	return tr("أصلح البرج واطلب النجدة") if journal.has_all_parts() \
			else tr("ينقص البرج %d قطع") % (Journal.PARTS.size() - journal.parts.size())


func interact() -> void:
	if world.story.journal.won:
		return
	if world.story.journal.has_all_parts():
		world.story.win()
	else:
		GameEvents.show_message(prompt())
