extends RefCounted
## Tests for food spoilage (a port of js/inventory/spoilage.js).

const T := preload("res://tests/test_framework.gd")
const Spoilage := preload("res://scripts/core/spoilage.gd")


static func run_all() -> void:
	_test_spoilage()


static func _test_spoilage() -> void:
	T.suite("spoilage")

	# Meat and berries rot, everything else does not.
	T.ok(Spoilage.spoil_seconds_for("raw_meat") > 0.0, "raw meat rots")
	T.ok(Spoilage.spoil_seconds_for("cooked_meat") > 0.0, "cooked meat rots")
	T.ok(Spoilage.spoil_seconds_for("berry") > 0.0, "berries rot")
	T.eq(Spoilage.spoil_seconds_for("water"), 0.0, "water never spoils")
	T.eq(Spoilage.spoil_seconds_for("bandage"), 0.0, "a bandage never spoils")
	T.ok(Spoilage.spoil_seconds_for("cooked_meat") > Spoilage.spoil_seconds_for("raw_meat"),
			"cooked meat keeps longer than raw meat")

	# The clock starts when the item is picked up and is not reset by more.
	var clock := {}
	Spoilage.start_spoiling("raw_meat", clock, 1000)
	T.eq(int(clock.get("raw_meat", 0)), 1000, "the clock starts")
	Spoilage.start_spoiling("raw_meat", clock, 5000)
	T.eq(int(clock.get("raw_meat", 0)), 1000, "the clock is not reset")
	Spoilage.start_spoiling("wood", clock, 5000)
	T.ok(not clock.has("wood"), "wood never rots")

	# Spoiled after its time, fresh before it.
	var seconds := Spoilage.spoil_seconds_for("raw_meat")
	T.ok(not Spoilage.is_spoiled("raw_meat", clock, int((seconds - 1) * 1000) + 1000), "fresh before the time")
	T.ok(Spoilage.is_spoiled("raw_meat", clock, int(seconds * 1000) + 1000), "spoiled after the time")

	# The penalty only applies once it is spoiled.
	T.eq(Spoilage.penalty("raw_meat", clock, 1000), 0.0, "no penalty while it is fresh")
	T.eq(Spoilage.penalty("raw_meat", clock, int(seconds * 1000) + 1000), 15.0, "spoiled raw meat costs health")
	T.ok(Spoilage.PENALTY["cooked_meat"] > Spoilage.PENALTY["raw_meat"],
			"spoiled cooked meat hurts more")

	# The list of what is spoiled, and the pruning of what is gone.
	var ids := Spoilage.spoiled_ids({"raw_meat": 0, "berry": 999999999}, int(seconds * 1000))
	T.ok(ids.has("raw_meat"), "the spoiled item is listed")
	T.ok(not ids.has("berry"), "the fresh item is not listed")

	var clock2 := {"raw_meat": 1, "berry": 2}
	Spoilage.prune(clock2, ["raw_meat"])
	T.ok(clock2.has("raw_meat"), "the kept clock stays")
	T.ok(not clock2.has("berry"), "the clock of a gone item is dropped")
