extends StaticBody3D
## A tent is a place to rest: the player recovers there (see Player._comfort).

func _ready() -> void:
	add_to_group("comfort")
