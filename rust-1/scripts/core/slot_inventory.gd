class_name SlotInventory
extends StorageInventory
## An inventory whose stacks keep their place: the bag with its belt, the box
## and the cupboard. The same item may fill several slots.
##
## items: Array of { id, count, slot }, used tools also { wear },
## food also { born }: the play time at which it was picked up. Slots 0 .. belt - 1 are the belt.
## Pure: no Node, no scene.

## What a player wants at hand goes to the belt first.
const HANDY := ["Tool", "Weapon", "Medical", "Food"]

## Play time in seconds, for food that rots. The world sets it forward.
static var clock := 0.0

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


## Seconds since the food in this slot was picked up.
func age(slot: int) -> float:
	return maxf(0.0, clock - float(at(slot).get("born", clock)))


func is_spoiled(slot: int) -> bool:
	return SpoilageSystem.is_spoiled(at(slot).get("id", ""), age(slot))


## Rotten food keeps to itself.
static func _mix(item: Dictionary, born: float) -> bool:
	var id: String = item["id"]
	return not item.has("born") or SpoilageSystem.is_spoiled(id, clock - item["born"]) == SpoilageSystem.is_spoiled(id, clock - born)


## Puts more on a stack. Its age becomes the average.
static func _grow(item: Dictionary, more: int, born: float) -> void:
	if item.has("born") and more > 0:
		item["born"] = (item["born"] * item["count"] + born * more) / (item["count"] + more)
	item["count"] += more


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


## Room for more of it that is fresh.
func room_for(id: String) -> int:
	if not _known(id):
		return 0
	var limit := stack_limit(id)
	var room := (max_slots - items.size()) * limit
	for item in items:
		if item["id"] == id and _mix(item, clock):
			room += limit - int(item["count"])
	return room


func can_accept(id: String, amount: int) -> bool:
	return amount > 0 and room_for(id) >= amount


func add(id: String, amount: int = 1) -> int:
	if not _known(id) or amount <= 0:
		return 0
	var left := amount - _fill(id, amount, 0, max_slots, clock)
	var parts := [[0, belt], [belt, max_slots]] if is_handy(id) else [[belt, max_slots], [0, belt]]
	for part in parts:
		left -= _place(id, left, part[0], part[1], clock)
	return amount - left


## Puts back a stack that lay on the ground, with its wear and its age.
## Returns the amount added.
func add_stack(stack: Dictionary) -> int:
	var id: String = stack.get("id", "")
	var amount := int(stack.get("count", 0))
	if not _known(id) or amount <= 0:
		return 0
	if stack_limit(id) == 1:
		var to := _place_for(id, 0, max_slots)
		if to < 0:
			return 0
		items.append(_copy(stack, 1, to))
		return 1
	var born := float(stack.get("born", clock))
	var left := amount - _fill(id, amount, 0, max_slots, born)
	var parts := [[0, belt], [belt, max_slots]] if is_handy(id) else [[belt, max_slots], [0, belt]]
	for part in parts:
		left -= _place(id, left, part[0], part[1], born)
	return amount - left


## Tops up the stacks that are there already. Returns the amount added.
func _fill(id: String, amount: int, low: int, high: int, born: float) -> int:
	var left := amount
	for item in _stacks(id):
		if item["slot"] >= low and item["slot"] < high and _mix(item, born):
			var more := mini(left, stack_limit(id) - int(item["count"]))
			_grow(item, more, born)
			left -= more
	return amount - left


## Starts new stacks in the empty slots. Returns the amount added.
func _place(id: String, amount: int, low: int, high: int, born: float) -> int:
	var left := amount
	while left > 0:
		var slot := free_slot(low, high)
		if slot < 0:
			break
		var some := mini(left, stack_limit(id))
		items.append(_copy({"id": id, "born": born}, some, slot))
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
	if there["id"] == id and _mix(there, item.get("born", clock)):
		amount = mini(amount, stack_limit(id) - int(there["count"]))
		_grow(there, amount, item.get("born", clock))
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
	if SpoilageSystem.can_spoil(item["id"]):
		out["born"] = float(item.get("born", clock))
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
	var born: float = item.get("born", clock)
	var moved := other._fill(id, amount, low, high, born)
	moved += other._place(id, amount - moved, low, high, born)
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
	var loose := items.filter(func(i: Dictionary) -> bool: return i["slot"] >= belt)
	for item in loose:
		items.erase(item)
	for id in Items.registry():
		for item in loose:
			if item["id"] != id:
				continue
			if stack_limit(id) == 1:
				items.append(_copy(item, 1, free_slot(belt, max_slots)))
				continue
			var born: float = item.get("born", clock)
			var left: int = item["count"] - _fill(id, item["count"], belt, max_slots, born)
			_place(id, left, belt, max_slots, born)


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
