extends Node
## Global event bus (Phase 6). Decouples player/world/buildings from HUD.

signal message_shown(text: String)
signal player_health_changed(current: float, max: float)
signal player_hunger_changed(current: float, max: float)
signal player_vitals_changed(thirst: float, stamina: float, temperature: float)
signal day_changed(day: int)
signal build_hint_changed(text: String, ok: bool)
signal target_changed(node: Node3D, has_hammer: bool)
signal storage_opened(node: Node3D)
signal build_mode_changed(active: bool)
signal build_tier_changed(tier: String)
signal inventory_changed
## The chosen belt slot, -1 = bare hands.
signal belt_changed(slot: int)
## The player did something that may count, like "kill:wolf" (see Journal).
signal deed_done(deed: String, amount: int)
signal goal_changed(journal: Journal)
## A creature was hit; health is 0..1.
signal creature_hit(creature_name: String, health: float)
signal player_hurt(amount: float)

func show_message(text: String) -> void:
	message_shown.emit(text)

func notify_build_tier(tier: String) -> void:
	build_tier_changed.emit(tier)

func notify_build_hint(text: String, ok: bool) -> void:
	build_hint_changed.emit(text, ok)

func notify_target(node: Node3D, has_hammer: bool) -> void:
	target_changed.emit(node, has_hammer)

func open_storage(node: Node3D) -> void:
	storage_opened.emit(node)

func notify_belt(slot: int) -> void:
	belt_changed.emit(slot)

func notify_day(day: int) -> void:
	day_changed.emit(day)

func notify_build_mode(active: bool) -> void:
	build_mode_changed.emit(active)

func notify_player_health(current: float, max: float) -> void:
	player_health_changed.emit(current, max)

func notify_player_hunger(current: float, max: float) -> void:
	player_hunger_changed.emit(current, max)

func notify_player_vitals(thirst: float, stamina: float, temperature: float) -> void:
	player_vitals_changed.emit(thirst, stamina, temperature)

func notify_inventory_changed() -> void:
	inventory_changed.emit()

func notify_deed(deed: String, amount := 1) -> void:
	deed_done.emit(deed, amount)

func notify_goal(journal: Journal) -> void:
	goal_changed.emit(journal)

func notify_hit(creature_name: String, health: float) -> void:
	creature_hit.emit(creature_name, health)

func notify_hurt(amount: float) -> void:
	player_hurt.emit(amount)
