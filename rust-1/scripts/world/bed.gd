extends Fixture
## Where the player wakes up after dying. At night one can sleep until morning.

const MORNING := 0.995  # just before sunrise, so the new day starts by itself
const DANGER := 25.0


func prompt() -> String:
	return tr("نم حتى الصباح") if world.is_night() else tr("اجعله مكان عودتك")


func interact() -> void:
	world.player.set_spawn(global_position + global_basis.x * 1.1 + Vector3(0, 0.3, 0))
	if not world.is_night():
		GameEvents.show_message(tr("ستعود إلى هذا السرير إذا متّ"))
	elif world.wildlife.danger_near(global_position, DANGER):
		GameEvents.show_message(tr("لا يمكنك النوم والخطر قريب!"))
	else:
		world.sleep_until(MORNING)
