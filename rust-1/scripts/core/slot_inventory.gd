class_name SlotInventory
extends StorageInventory
## An inventory whose stacks keep their place: the bag with its belt, the box
## and the cupboard. The same item may fill several slots.
##
## items: Array of { id, count, slot }, used tools also { wear }. Slots 0 .. belt - 1 are the belt.
## Pure: no Node, no scene.

## What a player wants at hand goes to the belt first.
const HANDY := ["Tool", "Weapon", "Medical", "Food"]

var belt := 0


func _init(slot_limit: int = 12, known_items = null, belt_slots: int = 0) -> void:
	super([], known_items, slot_limit)
	belt = belt_slots


## The stack in a slot, or {}.
func at(slot: int) -> Dictionary:
	for item in items:
		if item["slot"] == slot:
			return item
	return {}


## The first slot that holds this item, or -1. The belt comes first.
func find(id: String) -> int:
	var best := -1
	for item in items:
		if item["id"] == id and (best < 0 or item["slot"] < best):
			best = item["slot"]
	return best


## Each tool wears out by itself, so they do not stack.
static func stack_limit(id: String) -> int:
	return 1 if Weapons.LASTS.has(id) else Items.get_stack_limit(id)


## The first empty slot in [low, high), or -1.
func free_slot(low: int, high: int) -> int:
	for slot in range(low, mini(high, max_slots)):
		if at(slot).is_empty():
			return slot
	return -1


static func is_handy(id: String) -> bool:
	return Items.get_item(id).get("category", "") in HANDY


func count(id: String) -> int:
	var sum := 0
	for item in items:
		if item["id"] == id:
			sum += int(item["count"])
	return sum


func room_for(id: String) -> int:
	if not _known(id):
		return 0
	var limit := stack_limit(id)
	var room := (max_slots - items.size()) * limit
	for item in items:
		if item["id"] == id:
			room += limit - int(item["count"])
	return room


func can_accept(id: String, amount: int) -> bool:
	return amount > 0 and room_for(id) >= amount


func add(id: String, amount: int = 1) -> int:
	if not _known(id) or amount <= 0:
		return 0
	var left := amount - _fill(id, amount, 0, max_slots)
	var parts := [[0, belt], [belt, max_slots]] if is_handy(id) else [[belt, max_slots], [0, belt]]
	for part in parts:
		left -= _place(id, left, part[0], part[1])
	return amount - left


## Tops up the stacks that are there already. Returns the amount added.
func _fill(id: String, amount: int, low: int, high: int) -> int:
	var left := amount
	for item in _stacks(id):
		if item["slot"] >= low and item["slot"] < high:
			var more := mini(left, stack_limit(id) - int(item["count"]))
			item["count"] += more
			left -= more
	return amount - left


## Starts new stacks in the empty slots. Returns the amount added.
func _place(id: String, amount: int, low: int, high: int) -> int:
	var left := amount
	while left > 0:
		var slot := free_slot(low, high)
		if slot < 0:
			break
		var some := mini(left, stack_limit(id))
		items.append({"id": id, "count": some, "slot": slot})
		left -= some
	return amount - left


## The stacks of one item, in the order of their slots.
func _stacks(id: String) -> Array:
	var out := items.filter(func(item: Dictionary) -> bool: return item["id"] == id)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["slot"] < b["slot"])
	return out


## Takes from the back of the bag first, so the belt stays filled.
func remove(id: String, amount: int = 1) -> int:
	var left := maxi(0, amount)
	var stacks := _stacks(id)
	stacks.reverse()
	for item in stacks:
		left -= take(item["slot"], left)
	return maxi(0, amount) - left


## Takes from one slot. Returns the amount taken.
func take(slot: int, amount: int) -> int:
	var item := at(slot)
	if item.is_empty() or amount <= 0:
		return 0
	var some := mini(amount, int(item["count"]))
	item["count"] -= some
	if item["count"] <= 0:
		items.erase(item)
	return some


## Moves a stack (or a part of it) onto another slot: it fills an empty slot,
## joins the same item, or swaps with a different one. Returns the amount moved.
func move(from: int, other: SlotInventory, to: int, amount := 0) -> int:
	var item := at(from)
	if item.is_empty() or to < 0 or to >= other.max_slots or (other == self and from == to) or not other._known(item["id"]):
		return 0
	var id: String = item["id"]
	var all := int(item["count"])
	amount = all if amount <= 0 else mini(amount, all)
	var there := other.at(to)
	if there.is_empty():
		other.items.append(_copy(item, amount, to))
		return take(from, amount)
	if there["id"] == id:
		amount = mini(amount, stack_limit(id) - int(there["count"]))
		there["count"] += amount
		return take(from, amount)
	if amount < all or not _known(there["id"]):
		return 0
	items.erase(item)
	other.items.erase(there)
	items.append(_copy(there, there["count"], from))
	other.items.append(_copy(item, all, to))
	return all


static func _copy(item: Dictionary, amount: int, slot: int) -> Dictionary:
	var out := {"id": item["id"], "count": amount, "slot": slot}
	if int(item.get("wear", 0)) > 0:
		out["wear"] = int(item["wear"])
	return out


## Where one single thing goes by itself in [low, high), or -1.
func _place_for(id: String, low: int, high: int) -> int:
	var to := free_slot(low, high) if is_handy(id) else free_slot(maxi(low, belt), high)
	return to if to >= 0 else free_slot(low, high)


## Sends a stack to wherever it fits in [low, high) of another inventory.
func send(from: int, other: SlotInventory, low := 0, high := 9999) -> int:
	var item := at(from)
	if item.is_empty() or not other._known(item["id"]):
		return 0
	var id: String = item["id"]
	if stack_limit(id) == 1:
		return move(from, other, other._place_for(id, low, high))
	var amount := int(item["count"])
	var moved := other._fill(id, amount, low, high)
	moved += other._place(id, amount - moved, low, high)
	return take(from, moved)


## Puts half of a stack into an empty slot.
func split(from: int) -> int:
	var half := int(at(from).get("count", 0)) / 2
	var to := free_slot(belt, max_slots)
	if to < 0:
		to = free_slot(0, belt)
	return move(from, self, to, half) if half > 0 and to >= 0 else 0


## Joins and orders everything behind the belt.
func sort() -> void:
	var sums := {}
	var single := []
	for item in items.filter(func(i: Dictionary) -> bool: return i["slot"] >= belt):
		items.erase(item)
		if stack_limit(item["id"]) == 1:
			single.append(item)
		else:
			sums[item["id"]] = sums.get(item["id"], 0) + int(item["count"])
	for id in Items.registry():
		if sums.has(id):
			_place(id, sums[id], belt, max_slots)
		for item in single:
			if item["id"] == id:
				items.append(_copy(item, 1, free_slot(belt, max_slots)))


func to_array() -> Array:
	var out: Array = []
	for item in items:
		out.append(_copy(item, int(item["count"]), int(item["slot"])))
	return out


## Fills it from a save. Stacks of older saves have no slot: they go where they fit.
func load_array(data: Array) -> void:
	items = []
	var loose := []
	for entry in data:
		if not entry is Dictionary or not entry.get("id") is String or not _known(entry["id"]):
			continue
		var amount := int(entry.get("count", 0))
		var slot := int(entry.get("slot", -1))
		if slot >= 0 and slot < max_slots and at(slot).is_empty() and amount > 0:
			var some := mini(amount, stack_limit(entry["id"]))
			items.append(_copy(entry, some, slot))
			amount -= some
		loose.append([entry, amount])
	for pair in loose:
		var id: String = pair[0]["id"]
		var to := _place_for(id, 0, max_slots)
		if pair[1] == 1 and stack_limit(id) == 1 and to >= 0:
			items.append(_copy(pair[0], 1, to))
		else:
			add(id, pair[1])
