class_name Journal
extends RefCounted
## What the player should do next: first the lessons, then the radio tower;
## beside them one small job for the trader. Pure: it only counts deeds.
##
## A deed is a short text like "gather:wood", "make:hammer" or "kill:wolf".

const LESSONS := [
	{"text": "اضرب الأشجار واجمع 50 خشبًا", "deed": "gather:wood", "need": 50},
	{"text": "اضرب الصخور واجمع 20 حجرًا", "deed": "gather:stone", "need": 20},
	{"text": "اصنع فأسًا حجريًا ({craft_menu})", "deed": "make:stone_hatchet", "need": 1},
	{"text": "اصنع مخطط بناء ({craft_menu})", "deed": "make:building_plan", "need": 1},
	{"text": "أمسك المخطط وابنِ أساسًا", "deed": "build:foundation", "need": 1},
	{"text": "اصنع نار مخيم وضعها قبل الليل", "deed": "place:campfire", "need": 1},
	{"text": "اصنع رمحًا لتدافع عن نفسك", "deed": "make:spear", "need": 1},
	{"text": "اصطد أي حيوان وخذ لحمه", "deed": "kill:any", "need": 1},
	{"text": "ضع اللحم في النار ثم كُل لحمًا مطبوخًا", "deed": "eat:cooked_meat", "need": 1},
	{"text": "اصنع سريرًا: تعود إليه إذا متّ", "deed": "place:bed", "need": 1},
]

## The parts of the radio, in the order they are told about.
const PARTS := {
	"radio_cable": "السلك: في محطة الوقود عند الغزاة",
	"generator": "المولّد: في المنجم القديم عند الدب",
	"amplifier": "مكبّر الإشارة: مع زعيم الغزاة قرب البرج",
}

## Jobs of the trader, one after the other. reward: item -> count.
const JOBS := [
	{"id": "wood", "text": "أحضر الخشب: اجمع 300 خشب", "deed": "gather:wood", "need": 300, "reward": {"scrap": 20}},
	{"id": "rabbits", "text": "اصطد 3 أرانب", "deed": "kill:rabbit", "need": 3, "reward": {"scrap": 15, "seeds": 4}},
	{"id": "wolves", "text": "خلّصني من 4 ذئاب", "deed": "kill:wolf", "need": 4, "reward": {"scrap": 35, "bandage": 2}},
	{"id": "iron", "text": "اجمع 40 من خام الحديد", "deed": "gather:iron", "need": 40, "reward": {"scrap": 30, "frag": 20}},
	{"id": "crocodile", "text": "اقتل تمساح المستنقع", "deed": "kill:crocodile", "need": 1, "reward": {"scrap": 50, "syringe": 2}},
	{"id": "raiders", "text": "اهزم 3 غزاة", "deed": "kill:raider", "need": 3, "reward": {"scrap": 60, "hqm": 10}},
]

## For those who stay on the island, one after the other; the last one repeats.
const LATER := [
	{"text": "اصنع مسدسًا", "deed": "make:pistol", "need": 1, "reward": {"ammo": 20}},
	{"text": "اهزم 3 من حراس المختبر", "deed": "kill:scientist", "need": 3, "reward": {"hqm": 20, "scrap": 30}},
	{"text": "رقِّ 10 قطع من بيتك إلى الحجر", "deed": "upgrade:Stone", "need": 10, "reward": {"frag": 80}},
	{"text": "زعيم جديد يقود الغزاة ليلًا. اهزمه", "deed": "kill:brute", "need": 1, "reward": {"hqm": 30, "ammo": 20}},
	{"text": "رقِّ 5 قطع من بيتك إلى المعدن", "deed": "upgrade:Metal", "need": 5, "reward": {"scrap": 80, "syringe": 3}},
	{"text": "انجُ 5 ليالٍ أخرى", "deed": "survive:night", "need": 5, "reward": {"scrap": 50, "ammo": 10, "syringe": 1}},
]

var lesson := 0
## What was done for each lesson, also before its turn: deed -> how often.
var lesson_deeds: Dictionary = {}
## The number of the trader's job, and whether the player took it.
var job := 0
var job_count := 0
var job_taken := false
var parts: Array[String] = []
var won := false
## The number of the goal after the end, and how much of it is done.
var later := 0
var later_count := 0


## Counts a deed. Returns what it finished: "lesson", "job", "part", "later".
func record(deed: String, amount := 1) -> Array[String]:
	var done: Array[String] = []
	for entry in LESSONS:
		if _fits(entry["deed"], deed):
			lesson_deeds[entry["deed"]] = lesson_deeds.get(entry["deed"], 0) + amount
	while lesson < LESSONS.size() and _lesson_count() >= LESSONS[lesson]["need"]:
		lesson += 1
		done.append("lesson")
	if job_taken and not job_ready() and _fits(current_job()["deed"], deed):
		job_count = mini(job_count + amount, current_job()["need"])
		if job_ready():
			done.append("job")
	if won and lesson == LESSONS.size() and _fits(later_goal()["deed"], deed):
		later_count += amount
		if later_count >= later_goal()["need"]:
			done.append("later")
	var part := deed.trim_prefix("part:")
	if PARTS.has(part) and part != deed and not part in parts:
		parts.append(part)
		done.append("part")
	return done


func _lesson_count() -> int:
	return lesson_deeds.get(LESSONS[lesson]["deed"], 0)


static func _fits(wanted: String, deed: String) -> bool:
	return wanted == deed or wanted.ends_with(":any") and deed.begins_with(wanted.trim_suffix("any"))


func skip_lessons() -> void:
	lesson = LESSONS.size()


func has_all_parts() -> bool:
	return parts.size() == PARTS.size()


## The current goal: {text, have, need}.
func goal() -> Dictionary:
	if lesson < LESSONS.size():
		return {"text": LESSONS[lesson]["text"], "have": _lesson_count(), "need": LESSONS[lesson]["need"]}
	if won:
		return {"text": later_goal()["text"], "have": later_count, "need": later_goal()["need"]}
	for part in PARTS:
		if not part in parts:
			return {"text": PARTS[part], "have": parts.size(), "need": PARTS.size()}
	return {"text": "أصلح برج الراديو واطلب النجدة!", "have": parts.size(), "need": PARTS.size()}


func later_goal() -> Dictionary:
	return LATER[mini(later, LATER.size() - 1)]


## Goes on to the next goal and returns the reward of the finished one.
func finish_later() -> Dictionary:
	var reward: Dictionary = later_goal()["reward"]
	later += 1
	later_count = 0
	return reward


# --- the trader ---

## When all are done he starts again with the first.
func current_job() -> Dictionary:
	return JOBS[job % JOBS.size()]


func job_ready() -> bool:
	return job_taken and job_count >= current_job()["need"]


func take_job() -> void:
	job_taken = true


## Ends a finished job and returns its reward.
func finish_job() -> Dictionary:
	if not job_ready():
		return {}
	var reward: Dictionary = current_job()["reward"]
	job += 1
	job_count = 0
	job_taken = false
	return reward


# --- saving ---

func save_data() -> Dictionary:
	return {"lesson": lesson, "lesson_deeds": lesson_deeds.duplicate(), "job": job, "job_count": job_count,
			"job_taken": job_taken, "parts": parts.duplicate(), "won": won, "later": later, "later_count": later_count}


func load_data(saved: Dictionary) -> void:
	lesson = clampi(int(saved.get("lesson", 0)), 0, LESSONS.size())
	lesson_deeds = {}
	var deeds = saved.get("lesson_deeds")
	for entry in LESSONS:
		if deeds is Dictionary and deeds.has(entry["deed"]):
			lesson_deeds[entry["deed"]] = maxi(0, int(deeds[entry["deed"]]))
	if saved.has("lesson_count") and lesson < LESSONS.size():  # before 0.6.1
		lesson_deeds[LESSONS[lesson]["deed"]] = maxi(0, int(saved["lesson_count"]))
	job = maxi(0, int(saved.get("job", 0)))
	job_count = maxi(0, int(saved.get("job_count", 0)))
	job_taken = saved.get("job_taken") is bool and saved["job_taken"]
	won = saved.get("won") is bool and saved["won"]
	later = maxi(0, int(saved.get("later", 0)))
	later_count = maxi(0, int(saved.get("later_count", 0)))
	parts = []
	var list = saved.get("parts", [])
	if list is Array:
		for part in list:
			if PARTS.has(part) and not part in parts:
				parts.append(part)
