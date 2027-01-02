class_name Creatures
extends RefCounted
## Every animal and every enemy: how strong, how fast, and what it leaves.
## Pure data and logic, so the tests can check whether a fight is fair.

## mood: "shy" runs away, "calm" fights back, "wild" hunts the player.
## sees, reach: metres. windup: the warning before a hit, in seconds.
## fears_fire: stays out of the light of a fire. breaks: hits walls in its way.
## shoots: reach is how far its gun carries, and only what it can see is hit.
const TYPES := {
	"rabbit": {"name": "أرنب", "health": 15.0, "mood": "shy", "walk": 1.5, "run": 7.0, "sees": 10.0,
			"size": Vector3(0.45, 0.5, 0.6), "loot": {"raw_meat": 1, "leather": 1}},
	"deer": {"name": "غزال", "health": 60.0, "mood": "shy", "walk": 1.6, "run": 9.0, "sees": 17.0,
			"size": Vector3(0.7, 1.7, 1.5), "loot": {"raw_meat": 4, "leather": 3}},
	"chicken": {"name": "دجاجة", "health": 10.0, "mood": "shy", "walk": 0.9, "run": 4.6, "sees": 5.0,
			"size": Vector3(0.4, 0.6, 0.5), "loot": {"raw_meat": 1, "feather": 4, "egg": 1}},
	"boar": {"name": "خنزير بري", "health": 80.0, "mood": "calm", "walk": 1.3, "run": 6.6, "sees": 9.0,
			"damage": 15.0, "reach": 1.9, "wait": 1.6, "windup": 0.55,
			"size": Vector3(0.7, 0.9, 1.3), "loot": {"raw_meat": 5, "leather": 2}},
	"wolf": {"name": "ذئب", "health": 50.0, "mood": "wild", "walk": 1.6, "run": 6.2, "sees": 18.0,
			"damage": 12.0, "reach": 2.2, "wait": 1.2, "windup": 0.5, "fears_fire": true, "bleed": 0.25,
			"size": Vector3(0.6, 1.0, 1.4), "loot": {"raw_meat": 2, "leather": 2}},
	"snow_wolf": {"name": "ذئب الثلج", "health": 70.0, "mood": "wild", "walk": 1.6, "run": 6.4, "sees": 20.0,
			"damage": 15.0, "reach": 2.2, "wait": 1.2, "windup": 0.45, "fears_fire": true, "bleed": 0.25,
			"size": Vector3(0.6, 1.0, 1.4), "loot": {"raw_meat": 2, "leather": 3}},
	"bear": {"name": "دب", "health": 120.0, "mood": "wild", "walk": 1.2, "run": 5.8, "sees": 14.0,
			"damage": 20.0, "reach": 2.7, "wait": 1.5, "windup": 0.7, "bleed": 0.25, "breaks": true,
			"size": Vector3(1.1, 1.6, 2.2), "loot": {"raw_meat": 6, "leather": 8}},
	"crocodile": {"name": "تمساح", "health": 110.0, "mood": "wild", "walk": 0.8, "run": 4.3, "sees": 10.0,
			"damage": 25.0, "reach": 2.4, "wait": 1.8, "windup": 0.6, "bleed": 0.6, "swims": true,
			"size": Vector3(0.9, 0.6, 2.4), "loot": {"raw_meat": 4, "leather": 6}},
	"raider": {"name": "غازٍ", "health": 80.0, "mood": "wild", "walk": 1.5, "run": 5.2, "sees": 20.0,
			"damage": 14.0, "reach": 2.3, "wait": 1.4, "windup": 0.5, "breaks": true, "person": true,
			"size": Vector3(0.7, 1.8, 0.7), "loot": {"scrap": 12, "frag": 15, "cloth": 5}},
	"brute": {"name": "زعيم الغزاة", "health": 250.0, "mood": "wild", "walk": 1.1, "run": 4.1, "sees": 16.0,
			"damage": 30.0, "reach": 2.8, "wait": 2.0, "windup": 0.85, "breaks": true, "person": true, "masked": true,
			"size": Vector3(1.0, 2.0, 1.0), "loot": {"amplifier": 1, "scrap": 40, "frag": 60, "hqm": 10}},
	"scientist": {"name": "حارس المختبر", "health": 90.0, "mood": "wild", "walk": 1.3, "run": 4.4, "sees": 22.0,
			"damage": 10.0, "reach": 15.0, "wait": 1.5, "windup": 0.8, "shoots": true, "person": true,
			"size": Vector3(0.7, 1.8, 0.7), "loot": {"ammo": 8, "scrap": 12, "syringe": 1}},
}

## The player picks one when a new game starts.
const DIFFICULTY := {
	"easy": {"name": "سهل", "damage": 0.6, "pack": 0.5, "keep_bag": true},
	"normal": {"name": "عادي", "damage": 1.0, "pack": 1.0, "keep_bag": false},
	"hard": {"name": "صعب", "damage": 1.5, "pack": 1.6, "keep_bag": false},
}


static func difficulty(id: String) -> Dictionary:
	return DIFFICULTY.get(id, DIFFICULTY["normal"])


## How many wolves come on this night: more every second day, up to five.
static func night_pack(day: int, level: String) -> int:
	return clampi(roundi((1.0 + day * 0.5) * difficulty(level)["pack"]), 1, 5)


## Every third night from day 3 on, raiders look for the player's house. 0 = not tonight.
static func raid_size(day: int, level: String) -> int:
	if day < 3 or day % 3 != 0:
		return 0
	return clampi(roundi((1.0 + day / 3.0) * difficulty(level)["pack"]), 1, 5)
