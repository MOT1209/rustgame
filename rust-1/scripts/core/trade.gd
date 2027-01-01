class_name Trade
extends RefCounted
## What the trader sells and buys. Pure data.

## [what the player gives, what he gets]
const DEALS := [
	[{"scrap": 8}, {"bandage": 2}],
	[{"scrap": 15}, {"syringe": 1}],
	[{"scrap": 6}, {"water": 2}],
	[{"scrap": 8}, {"canned_food": 1}],
	[{"scrap": 10}, {"arrow": 10}],
	[{"scrap": 12}, {"seeds": 5}],
	[{"scrap": 25}, {"hqm": 5}],
	[{"scrap": 20}, {"lgf": 10}],
	[{"leather": 5}, {"scrap": 10}],
	[{"cloth": 20}, {"scrap": 10}],
	[{"cooked_meat": 4}, {"scrap": 12}],
	[{"stone": 200}, {"scrap": 8}],
]


static func can(deal: Array, bag: SlotInventory) -> bool:
	for id in deal[0]:
		if not bag.has(id, deal[0][id]):
			return false
	for id in deal[1]:
		if bag.room_for(id) < deal[1][id]:
			return false
	return true
