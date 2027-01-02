class_name Fixtures
extends RefCounted
## Everything that is placed on the ground as one thing: fires, boxes, benches,
## fences. Keyed by the item it is placed from. Pure data.

## kind: the name in a save. size: the box of the green ghost and of the collider.
## cost: paid when placing (default: the item itself). slots: it stores things.
## makes: see Processor. heals: [radius, health per second], not the hungry.
## fire: it burns the wood that lies in it. walkable: the
## collider follows the model. script: a fixture that does something special.
const ALL := {
	"tent": {"kind": "Tent", "size": Vector3(3.0, 2.2, 3.2), "cost": {"wood": 50}, "health": 100.0, "heals": [3.5, 0.5]},
	"campfire": {"kind": "Bonfire", "size": Vector3(1.4, 0.7, 1.4), "health": 100.0, "fire": true, "heals": [4.0, 1.0], "slots": 6,
			"makes": [
				{"in": {"raw_meat": 1}, "out": {"cooked_meat": 1}, "time": 8.0},
				{"in": {"egg": 1}, "out": {"fried_egg": 1}, "time": 6.0},
			], "note": "الخشب يبقيها مشتعلة\nوضع لحمًا أو بيضًا فيُطبخ"},
	"wooden_box": {"kind": "Box", "size": Vector3(1.28, 0.95, 0.88), "health": 150.0, "slots": 12},
	"bed": {"kind": "Bed", "size": Vector3(1.2, 0.7, 2.1), "health": 100.0, "script": "res://scripts/world/bed.gd"},
	"workbench": {"kind": "Workbench", "size": Vector3(1.9, 1.8, 0.9), "health": 200.0, "use": "craft"},
	"anvil": {"kind": "Anvil", "size": Vector3(0.9, 0.95, 0.7), "health": 400.0, "use": "craft"},
	"furnace": {"kind": "Furnace", "size": Vector3(1.9, 2.3, 1.9), "health": 400.0, "slots": 6, "glow": true,
			"makes": [
				{"in": {"iron": 1, "wood": 2}, "out": {"frag": 1}, "time": 8.0, "batch": 10},
				{"in": {"sulfur": 2, "wood": 3}, "out": {"lgf": 1}, "time": 12.0, "batch": 5},
			], "note": "ضع خام حديد وخشبًا ← قطع معدن\nأو كبريتًا وخشبًا ← وقود"},
	"cooking_pot": {"kind": "Pot", "size": Vector3(1.4, 1.5, 1.4), "health": 120.0, "fire": true, "heals": [4.0, 1.0], "slots": 6,
			"makes": [
				{"in": {"raw_meat": 1, "carrot": 2, "water": 1}, "out": {"stew": 1}, "time": 14.0},
				{"in": {"raw_meat": 1}, "out": {"cooked_meat": 1}, "time": 8.0},
			], "note": "تحتاج خشبًا لتشتعل\nلحم + جزرتان + ماء ← حساء"},
	"drying_rack": {"kind": "Rack", "size": Vector3(1.9, 1.6, 0.8), "health": 100.0, "slots": 6,
			"makes": [{"in": {"raw_meat": 1}, "out": {"jerky": 1}, "time": 30.0, "batch": 5}],
			"note": "ضع لحمًا نيئًا ← قديد لا يفسد"},
	"rain_collector": {"kind": "Rain", "size": Vector3(1.5, 1.7, 1.5), "health": 120.0, "slots": 3,
			"makes": [{"in": {}, "out": {"water": 1}, "time": 90.0, "most": 10, "rain": 5.0}],
			"note": "يجمع الماء وحده\nوأسرع بكثير تحت المطر"},
	"farm": {"kind": "Farm", "size": Vector3(2.1, 0.5, 1.5), "health": 120.0, "slots": 6, "walkable": true,
			"makes": [{"in": {"seeds": 1, "water": 1}, "out": {"carrot": 5}, "time": 120.0, "rain": 1.5}],
			"note": "ضع بذورًا وماء ← جزر"},
	"palisade": {"kind": "Palisade", "size": Vector3(3.0, 3.0, 0.4), "health": 500.0, "fence": true},
	"gate": {"kind": "Gate", "size": Vector3(3.9, 3.4, 0.4), "health": 500.0, "fence": true, "script": "res://scripts/world/gate.gd"},
	"watchtower": {"kind": "Tower", "size": Vector3(3.4, 8.0, 3.6), "health": 600.0, "walkable": true, "ladder": Vector3(0, 0, 1.75)},
	"spikes": {"kind": "Spikes", "size": Vector3(2.9, 0.9, 1.2), "health": 250.0, "script": "res://scripts/world/spikes.gd"},
	"bridge": {"kind": "Bridge", "size": Vector3(1.8, 0.5, 5.0), "health": 250.0, "walkable": true, "over_water": true},
}


static func cost_of(id: String) -> Dictionary:
	return ALL[id].get("cost", {id: 1})


## The item that places this kind, or "".
static func item_of(kind: String) -> String:
	for id in ALL:
		if ALL[id]["kind"] == kind:
			return id
	return ""
