class_name Clothing
extends RefCounted
## What the player can wear: one suit for the body and a shield on the arm.

## armor: the part of a hit it takes away. warmth: the part of the cold it keeps
## out. speed: a heavy suit slows down.
## sealed: no radiation comes through.
const SUITS := {
	"cloth_suit": {"armor": 0.05, "warmth": 0.25, "speed": 1.0, "look": "cloth"},
	"leather_suit": {"armor": 0.20, "warmth": 0.40, "speed": 1.0, "look": "leather"},
	"winter_coat": {"armor": 0.10, "warmth": 0.85, "speed": 0.97, "look": "winter"},
	"metal_armor": {"armor": 0.45, "warmth": 0.15, "speed": 0.85, "look": "armor"},
	"hazmat_suit": {"armor": 0.05, "warmth": 0.30, "speed": 0.95, "look": "hazmat", "sealed": true},
}
const SHIELD_BLOCK := 0.6
const SHIELD_STAMINA := 8.0


## "body", "shield", or "" when it can not be worn.
static func part_of(id: String) -> String:
	return "shield" if id == "shield" else ("body" if SUITS.has(id) else "")


static func suit(id: String) -> Dictionary:
	return SUITS.get(id, {"armor": 0.0, "warmth": 0.0, "speed": 1.0, "look": ""})


## What is left of a hit. A shield only helps against what comes from the front.
static func soften(damage: float, body: String, shielded: bool) -> float:
	var left: float = damage * (1.0 - suit(body)["armor"])
	return left * (1.0 - SHIELD_BLOCK) if shielded else left
