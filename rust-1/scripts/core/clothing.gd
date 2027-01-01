class_name ClothingRules
extends RefCounted
## Where each garment is worn and what it protects from.

const SLOTS := ["head", "face", "chest", "armor", "legs", "hands", "feet"]
## id -> [slot, against hits, against cold, against radiation]
const ITEMS := {
	"cloth_cap": ["head", 0.02, 0.04, 0.0], "cloth_shirt": ["chest", 0.04, 0.05, 0.0], "cloth_pants": ["legs", 0.04, 0.03, 0.0],
	"bandana": ["face", 0.02, 0.04, 0.0],
	"wolf_hood": ["head", 0.05, 0.10, 0.0], "hide_vest": ["chest", 0.08, 0.14, 0.0], "hide_pants": ["legs", 0.07, 0.11, 0.0],
	"leather_gloves": ["hands", 0.03, 0.05, 0.0], "leather_boots": ["feet", 0.03, 0.06, 0.0],
	"metal_mask": ["face", 0.12, 0.02, 0.0], "metal_plate": ["armor", 0.22, 0.03, 0.0],
	"hazmat": ["chest", 0.15, 0.25, 0.85],
}
const MOST := 0.75


static func slot_of(id: String) -> int:
	return SLOTS.find(ITEMS[id][0]) if ITEMS.has(id) else -1


## { hit, cold, rad } of everything worn. Nothing fits over or under the suit.
static func protection(ids: Array) -> Dictionary:
	var sum := [0.0, 0.0, 0.0]
	for id in (["hazmat"] if "hazmat" in ids else ids):
		if ITEMS.has(id):
			for i in 3:
				sum[i] += ITEMS[id][i + 1]
	return {"hit": minf(sum[0], MOST), "cold": minf(sum[1], MOST), "rad": minf(sum[2], 0.9)}


## The seven places on the body. Each takes only its own kind.
class Wear extends SlotInventory:
	func _init() -> void:
		super(SLOTS.size(), GameItems.registry())

	func accepts(id: String, slot: int) -> bool:
		return ClothingRules.slot_of(id) == slot

	func ids() -> Array:
		return items.map(func(item: Dictionary) -> String: return item["id"])
