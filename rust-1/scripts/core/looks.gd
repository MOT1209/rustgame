class_name Looks
extends RefCounted
## Who the player is: man or woman, skin, hair, beard. Chosen once per game.

const SKINS := [Color(0.80, 0.56, 0.40), Color(0.93, 0.74, 0.58), Color(0.60, 0.39, 0.26), Color(0.36, 0.23, 0.16)]
const HAIRS := [Color(0.24, 0.15, 0.10), Color(0.08, 0.07, 0.08), Color(0.62, 0.42, 0.20), Color(0.55, 0.22, 0.12)]
const FIRST := {"woman": false, "skin": 0, "hair": 0, "beard": true}


## A look from a save; whatever is missing or wrong becomes the first one.
static func read(saved: Variant) -> Dictionary:
	var out := FIRST.duplicate()
	if saved is Dictionary:
		out["woman"] = saved.get("woman", false) == true
		out["beard"] = saved.get("beard", true) == true
		out["skin"] = clampi(int(saved.get("skin", 0)), 0, SKINS.size() - 1)
		out["hair"] = clampi(int(saved.get("hair", 0)), 0, HAIRS.size() - 1)
	return out


## The same in the words of PeopleModels.human().
static func person(look: Dictionary) -> Dictionary:
	return {"skin": SKINS[look["skin"]], "hair": HAIRS[look["hair"]], "beard": look["beard"] and not look["woman"],
			"long": look["woman"], "slim": look["woman"]}
