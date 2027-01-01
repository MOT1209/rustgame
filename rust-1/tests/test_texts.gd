extends RefCounted
## Every Arabic text a player can read must have an English one, with the same
## places for numbers and names.

const T := preload("res://tests/test_framework.gd")
const FOLDERS := ["core", "art", "world", "player", "ui"]
const SCENES := ["res://scenes/ui/main_menu.tscn"]


static func run_all() -> void:
	T.suite("texts in both languages")
	var english: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/island/en.json"))
	var found := {}
	for folder in FOLDERS:
		for file in DirAccess.get_files_at("res://scripts/" + folder):
			if file.ends_with(".gd"):
				_collect(FileAccess.get_file_as_string("res://scripts/%s/%s" % [folder, file]), found)
	for scene in SCENES:
		_collect(FileAccess.get_file_as_string(scene), found)
	T.ok(found.size() > 200, "the texts are found (%d)" % found.size())
	for text in found:
		if not english.has(text):
			T.ok(false, "no English for: %s" % text)
			continue
		T.eq(_places(english[text]), _places(text), "same places in: %s" % english[text])
	for text in english:
		if not found.has(text):
			T.ok(false, "nobody says any more: %s" % text)


## All quoted texts with Arabic letters, without the comments.
static func _collect(source: String, into: Dictionary) -> void:
	var quoted := RegEx.create_from_string('"((?:[^"\\\\]|\\\\.)*)"')
	var arabic := RegEx.create_from_string("[\\x{0600}-\\x{06FF}]")
	for line in source.split("\n"):
		if line.strip_edges().begins_with("#"):
			continue
		for hit in quoted.search_all(line):
			var text := hit.get_string(1).c_unescape()
			if arabic.search(text) != null:
				into[text] = true


static func _places(text: String) -> Array:
	var out := []
	for hit in RegEx.create_from_string("%[ds]|\\{\\w+\\}").search_all(text):
		out.append(hit.get_string())
	return out
