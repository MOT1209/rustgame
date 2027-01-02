extends Node
## Sound, picture, language and how hard a new game is. Kept in their own file, like the controls.

signal changed

const FILE := "user://settings.cfg"
const QUALITY := ["low", "medium", "high"]
const LANGUAGES := {"ar": "العربية", "en": "English"}
const LOW_LINES := 800.0  # phone screens have far more than a phone can draw smoothly
const TRANSLATION := "res://data/island/en.json"

## Tests point this at their own file.
var path := FILE
var sound := 0.8
var music := 0.6
var quality := "high"
var language := "ar"
var difficulty := "normal"


func _ready() -> void:
	quality = "low" if OS.has_feature("mobile") or OS.has_feature("web") else "high"
	if OS.has_feature("mobile"):
		Engine.max_fps = 60  # a 120 Hz screen only empties the battery
	_add_english()
	load_file()
	get_window().size_changed.connect(_fit_resolution)


## The Arabic text in the scripts is the key, the file has the English for it.
func _add_english() -> void:
	var english := Translation.new()
	english.locale = "en"
	var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TRANSLATION))
	for arabic in texts:
		english.add_message(arabic, texts[arabic])
	TranslationServer.add_translation(english)


func put(entry: String, value: Variant) -> void:
	set(entry, value)
	apply()
	save_file()


func apply() -> void:
	TranslationServer.set_locale(language)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Effects"), sound)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Music"), music)
	var window := get_viewport()
	window.msaa_3d = {"low": Viewport.MSAA_DISABLED, "medium": Viewport.MSAA_2X, "high": Viewport.MSAA_4X}[quality]
	RenderingServer.directional_shadow_atlas_set_size({"low": 1024, "medium": 2048, "high": 4096}[quality], true)
	_fit_resolution()
	changed.emit()


## The low picture is drawn smaller and stretched; texts and buttons stay sharp.
func _fit_resolution() -> void:
	var size := get_window().size
	get_viewport().scaling_3d_scale = clampf(LOW_LINES / maxi(1, mini(size.x, size.y)), 0.5, 1.0) if quality == "low" else 1.0


func grass_part() -> float:
	return {"low": 0.4, "medium": 0.7, "high": 1.0}[quality]


func save_file() -> void:
	var file := ConfigFile.new()
	for entry in ["sound", "music", "quality", "language", "difficulty"]:
		file.set_value("settings", entry, get(entry))
	if file.save(path) != OK:
		push_warning("the settings could not be saved")


func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(path) == OK:
		for entry in ["sound", "music"]:
			var v = file.get_value("settings", entry, get(entry))
			if v is float or v is int:
				set(entry, clampf(v, 0.0, 1.0))
		if file.get_value("settings", "quality", "") in QUALITY:
			quality = file.get_value("settings", "quality")
		if LANGUAGES.has(file.get_value("settings", "language", "")):
			language = file.get_value("settings", "language")
		if Creatures.DIFFICULTY.has(file.get_value("settings", "difficulty", "")):
			difficulty = file.get_value("settings", "difficulty")
	apply()
