class_name BuildRules
extends RefCounted
## The building rules: pieces, prices, tiers, and which piece may stand where.
## Pure data and logic (no nodes), so the tests can check it directly.
##
## The world is a grid of 3 m cells. A piece sits in a SLOT:
##   foundation  one per cell                "f/cx/cz"   (also the corner: half a cell)
##   wall kinds  one per cell EDGE and level "w/level/cx/cz/side"
##   floor, roof one per cell and level      "c/level/cx/cz"
##   stairs, cupboard one per cell and level "s/level/cx/cz"
##   slant       the wall across a corner    "d/level/cx/cz"
##
## A corner is a triangle that fills half a cell. Its `side` says which two
## edges it touches: side and side + 1.

const CELL := 3.0
const LEVEL := 3.0
const MAX_LEVEL := 4
const TIERS_PATH := "res://data/seed/building_tiers.json"
const REPAIR_FRACTION := 0.10
## Daily upkeep, as a share of what a piece cost to upgrade.
const UPKEEP_FRACTION := 0.02
const DECAY_PER_DAY := 0.20

const PIECES := {
	"foundation": {"name": "أساس", "cost": {"wood": 10}},
	"wall": {"name": "جدار", "cost": {"wood": 10}},
	"window": {"name": "نافذة", "cost": {"wood": 10}},
	"door": {"name": "مدخل باب", "cost": {"wood": 10}},
	"floor": {"name": "أرضية", "cost": {"wood": 10}},
	"stairs": {"name": "درج", "cost": {"wood": 10}},
	"roof": {"name": "سقف", "cost": {"wood": 10}},
	"cupboard": {"name": "خزانة الحماية", "cost": {"wood": 100}},
	"half": {"name": "نصف جدار", "cost": {"wood": 5}},
	"bars": {"name": "نافذة بقضبان", "cost": {"wood": 15}},
	"garage": {"name": "مدخل كراج", "cost": {"wood": 10}},
	"corner": {"name": "أساس مثلث", "cost": {"wood": 5}},
	"corner_floor": {"name": "أرضية مثلثة", "cost": {"wood": 5}},
	"slant": {"name": "جدار مائل", "cost": {"wood": 14}},
}
const WALLS := ["wall", "window", "door", "half", "bars", "garage"]
const GROUND := ["foundation", "corner"]
const CEILING := ["floor", "roof", "corner_floor"]
const CORNERS := ["corner", "corner_floor", "slant"]
const SIDES := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]
const DIAGONALS := [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(-1, 1)]

static var _tiers: Array = []

## slot key -> {piece, cell, level, side, base}
var slots: Dictionary = {}


# --- tiers ---

static func tiers() -> Array:
	if _tiers.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(TIERS_PATH))
		if parsed is Dictionary:
			_tiers = parsed.get("tiers", [])
	return _tiers


static func tier_index(tier: String) -> int:
	for i in tiers().size():
		if tiers()[i]["tier"] == tier:
			return i
	return 0


static func max_health(tier: String) -> float:
	return float(tiers()[tier_index(tier)]["maxHealth"])


## What it costs to reach a tier: {item: count}.
static func tier_cost(tier: String) -> Dictionary:
	var out := {}
	for entry in tiers()[tier_index(tier)]["upgradeCost"]:
		out[entry["itemId"]] = int(entry["count"])
	return out


static func next_tier(tier: String) -> String:
	var i := tier_index(tier) + 1
	return tiers()[i]["tier"] if i < tiers().size() else ""


static func repair_cost(tier: String) -> Dictionary:
	var out := tier_cost(tier)
	for item in out:
		out[item] = ceili(out[item] * REPAIR_FRACTION)
	return out


## The daily upkeep of many pieces together.
static func upkeep(tier_list: Array) -> Dictionary:
	var sums := {}
	for tier in tier_list:
		var cost := tier_cost(tier)
		for item in cost:
			sums[item] = sums.get(item, 0.0) + cost[item] * UPKEEP_FRACTION
	for item in sums:
		sums[item] = ceili(sums[item] - 0.0001)
	return sums


# --- slots ---

## An edge belongs to two cells; always name it from the same one.
static func edge(cell: Vector2i, side: int) -> Array:
	if side == 2:
		return [cell + SIDES[2], 0]
	if side == 3:
		return [cell + SIDES[3], 1]
	return [cell, side]


static func key_of(piece: String, cell: Vector2i, level: int, side: int) -> String:
	if piece in GROUND:
		return "f/%d/%d" % [cell.x, cell.y]
	if piece in WALLS:
		return "w/%d/%d/%d/%d" % [level, cell.x, cell.y, side]
	return "%s/%d/%d/%d" % ["d" if piece == "slant" else ("c" if piece in CEILING else "s"), level, cell.x, cell.y]


static func entry(piece: String, cell: Vector2i, level: int, side: int, base: float) -> Dictionary:
	if piece in WALLS:
		var e := edge(cell, side)
		cell = e[0]
		side = e[1]
	return {"piece": piece, "cell": cell, "level": level, "side": side, "base": base,
			"key": key_of(piece, cell, level, side)}


## Where an entry stands in the world.
static func transform_of(e: Dictionary) -> Transform3D:
	var pos := Vector3(e["cell"].x * CELL, e["base"] + e["level"] * LEVEL, e["cell"].y * CELL)
	var turn: float = e["side"] * PI * 0.5
	if e["piece"] in WALLS:
		pos += Vector3(SIDES[e["side"]].x, 0, SIDES[e["side"]].y) * CELL * 0.5
	elif e["piece"] == "slant":
		turn += PI * 0.25
	return Transform3D(Basis(Vector3.UP, turn), pos)


func add(e: Dictionary) -> void:
	slots[e["key"]] = e


func remove(key: String) -> void:
	slots.erase(key)


func _has(piece: String, cell: Vector2i, level: int, side := 0) -> bool:
	return slots.has(key_of(piece, cell, level, side))


func _wall_at(cell: Vector2i, level: int, side: int) -> bool:
	var e := edge(cell, side)
	var slot = slots.get(key_of("wall", e[0], level, e[1]))
	return slot != null and slot["piece"] != "half"  # nothing rests on half a wall


func _has_wall(cell: Vector2i, level: int) -> bool:
	for side in 4:
		if _wall_at(cell, level, side):
			return true
	return slots.has(key_of("slant", cell, level, 0))


## Does a corner that lies like `turn` touch this edge?
static func touches(turn: int, side: int) -> bool:
	return side == turn or side == (turn + 1) % 4


## Something to stand on: a foundation, or a floor on the upper levels.
## With a side: does it reach this edge? Half a cell only touches two.
func _standable(cell: Vector2i, level: int, side := -1) -> bool:
	var slot = slots.get(key_of("foundation" if level == 0 else "floor", cell, level, 0))
	if slot == null or slot["piece"] == "roof":
		return false
	return not slot["piece"] in CORNERS or (side >= 0 and touches(slot["side"], side))


func is_supported(e: Dictionary) -> bool:
	var cell: Vector2i = e["cell"]
	var level: int = e["level"]
	match e["piece"]:
		"foundation", "corner":
			return true
		"slant":
			var under = slots.get(key_of("foundation" if level == 0 else "floor", cell, level, 0))
			if under != null and under["piece"] in CORNERS and under["side"] == e["side"]:
				return true
			var lower = slots.get(key_of("slant", cell, level - 1, 0))
			return lower != null and lower["side"] == e["side"]
		"corner_floor":
			var wall = slots.get(key_of("slant", cell, level - 1, 0))
			if wall != null:
				return wall["side"] == e["side"]
			return _wall_at(cell, level - 1, e["side"]) or _wall_at(cell, level - 1, (e["side"] + 1) % 4)
		"floor":
			if _has_wall(cell, level - 1):
				return true
			for side: Vector2i in SIDES:
				if _standable(cell + side, level) and _has_wall(cell + side, level - 1):
					return true
			return false
		"roof":
			return _has_wall(cell, level - 1)
		"stairs", "cupboard":
			return _standable(cell, level)
	if _standable(cell, level, e["side"]) or _standable(cell + SIDES[e["side"]], level, (e["side"] + 2) % 4):
		return true
	return level > 0 and _wall_at(cell, level - 1, e["side"])


## Stairs need the ceiling above them to stay open.
func _blocks_stairs(e: Dictionary) -> bool:
	if e["piece"] == "stairs":
		return slots.has(key_of("floor", e["cell"], e["level"] + 1, 0))
	if e["piece"] in CEILING:
		var below = slots.get(key_of("stairs", e["cell"], e["level"] - 1, 0))
		return below != null and below["piece"] == "stairs"
	return false


func is_allowed(e: Dictionary) -> bool:
	return not slots.has(e["key"]) and e["level"] <= MAX_LEVEL and is_supported(e) and not _blocks_stairs(e)


## Every free slot where this piece could go now (not for foundations).
## `near` (cell, level, base) -> bool leaves cells out before the slow checks.
func options(piece: String, turn := 0, near := Callable()) -> Array:
	var found := {}
	var seen := {}  # a cell and level is checked once, however many pieces are around it
	var steps := [Vector2i.ZERO] + SIDES
	var sides := [0, 1, 2, 3] if piece in WALLS or piece == "slant" else [turn]
	var lowest := 1 if piece in CEILING else 0
	var around := {}
	for slot in slots.values():
		var place := Vector3i(slot["cell"].x, slot["level"], slot["cell"].y)
		if around.has(place):
			continue
		around[place] = true
		for step: Vector2i in steps:
			var cell: Vector2i = slot["cell"] + step
			for level: int in [slot["level"], slot["level"] + 1]:
				var spot := Vector3i(cell.x, level, cell.y)
				if level < lowest or seen.has(spot):
					continue
				seen[spot] = true
				if near.is_valid() and not near.call(cell, level, slot["base"]):
					continue
				for side: int in sides:
					var e := entry(piece, cell, level, side, slot["base"])
					if not found.has(e["key"]) and is_allowed(e):
						found[e["key"]] = e
	return found.values()


## The height that a foundation must share with its neighbours, or NAN.
## Corner to corner counts too, or the piece between them can only match one.
func neighbour_base(cell: Vector2i) -> float:
	for step: Vector2i in SIDES + DIAGONALS:
		var slot = slots.get(key_of("foundation", cell + step, 0, 0))
		if slot != null:
			return slot["base"]
	return NAN


## How firmly a piece stands, 1 = on the ground. Every wall and every floor
## on the way up takes a little.
func stability(key: String, deep := 0) -> float:
	var e = slots.get(key)
	if e == null or deep > 12:
		return 0.0
	var cell: Vector2i = e["cell"]
	var level: int = e["level"]
	var best := 0.0
	match e["piece"]:
		"foundation", "corner":
			return 1.0
		"floor", "roof", "corner_floor":
			for side in 4:
				var w := edge(cell, side)
				if _wall_at(cell, level - 1, side):
					best = maxf(best, stability(key_of("wall", w[0], level - 1, w[1]), deep + 1) * 0.9)
			best = maxf(best, stability(key_of("slant", cell, level - 1, 0), deep + 1) * 0.9)
			if best == 0.0:
				for step: Vector2i in SIDES:
					if _has_wall(cell + step, level - 1):
						best = maxf(best, stability(key_of("floor", cell + step, level, 0), deep + 1) * 0.55)
			return best
		"stairs", "cupboard":
			return stability(key_of("foundation" if level == 0 else "floor", cell, level, 0), deep + 1) * 0.95
	var under := [cell] if e["piece"] == "slant" else [cell, cell + SIDES[e["side"]]]
	for at: Vector2i in under:
		best = maxf(best, stability(key_of("foundation" if level == 0 else "floor", at, level, 0), deep + 1) * 0.92)
	return maxf(best, stability(key_of(e["piece"], cell, level - 1, e["side"]), deep + 1) * 0.88)


## Removes everything that has lost its support. Returns the removed keys.
func collapse() -> Array:
	var gone := []
	var changed := true
	while changed:
		changed = false
		for key in slots.keys():
			if not is_supported(slots[key]):
				slots.erase(key)
				gone.append(key)
				changed = true
	return gone
