class_name WeatherState
extends RefCounted
## Which weather it is and when it changes. The light and fog numbers come from
## the shared data/seed/weather_states.json; fog and the odd storm are ours.
## Pure: the world does the drawing.

const PATH := "res://data/seed/weather_states.json"
const OWN := {
	"storm": {"weight": 6},
	"fog": {"id": "fog", "lightMod": 0.85, "fogMod": 9.0, "weight": 10},
}
const NAMES := {"clear": "صافٍ", "cloudy": "غائم", "rain": "مطر", "storm": "عاصفة", "fog": "ضباب"}

static var _states: Dictionary = {}

var id := "clear"
var left := 200.0


static func states() -> Dictionary:
	if _states.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		for entry in parsed.values()[0] if parsed is Dictionary else []:
			_states[entry["id"]] = entry.duplicate()
		for key in OWN:
			_states[key] = _states.get(key, {}).duplicate()
			_states[key].merge(OWN[key], true)
	return _states


func data() -> Dictionary:
	return states().get(id, {})


## 0 = dry, 1 = pouring.
func rain() -> float:
	return {"rain": 0.6, "storm": 1.0}.get(id, 0.0)


## Lets time pass. Returns true when the weather changed.
func advance(delta: float, rng: RandomNumberGenerator) -> bool:
	left -= delta
	if left > 0.0:
		return false
	var sum := 0.0
	for key in states():
		sum += float(states()[key]["weight"]) if key != id else 0.0
	var pick := rng.randf() * sum
	for key in states():
		if key == id:
			continue
		pick -= float(states()[key]["weight"])
		if pick <= 0.0:
			id = key
			break
	left = rng.randf_range(90.0, 240.0)
	return true


func load_data(data: Variant) -> void:
	if data is Dictionary and states().has(data.get("id", "")):
		id = data["id"]
		left = clampf(float(data.get("left", 60.0)), 1.0, 300.0)
