extends RefCounted
## Tests for the lessons, the radio parts and the trader's jobs.

const T := preload("res://tests/test_framework.gd")


static func run_all() -> void:
	T.suite("journal")
	var j := Journal.new()
	T.eq(j.goal()["need"], 50, "it starts with wood")
	T.eq(j.record("gather:stone", 99).size(), 0, "nothing is finished by stone")
	T.eq(j.record("gather:wood", 20).size(), 0, "not enough wood")
	T.eq(j.goal()["have"], 20, "the progress is kept")
	T.eq(j.record("gather:wood", 30), ["lesson", "lesson"] as Array[String], "wood is done, and so is the stone from before")
	for lesson in Journal.LESSONS.slice(2):
		j.record(lesson["deed"].replace(":any", ":deer"), lesson["need"])
	T.eq(j.lesson, Journal.LESSONS.size(), "every lesson can be finished")

	var early := Journal.new()
	early.record("make:stone_hatchet")
	early.record("gather:stone", 20)
	early.record("gather:wood", 49)
	T.eq(early.lesson, 0, "one piece of wood is missing")
	early.load_data(JSON.parse_string(JSON.stringify(early.save_data())))
	early.record("gather:wood")
	T.eq(early.goal()["text"], Journal.LESSONS[3]["text"], "nobody has to make a second hatchet")
	early.load_data({"lesson": 0, "lesson_count": 30})
	T.eq(early.goal()["have"], 30, "an older save keeps its progress")

	T.eq(j.goal()["text"], Journal.PARTS["radio_cable"], "then the radio")
	T.eq(j.record("part:generator"), ["part"] as Array[String], "a part is found")
	T.eq(j.record("part:generator").size(), 0, "but only once")
	T.eq(j.record("part:wood").size(), 0, "wood is no part")
	j.record("part:radio_cable")
	T.ok(not j.has_all_parts(), "two are not enough")
	j.record("part:amplifier")
	T.ok(j.has_all_parts(), "three are")
	j.won = true
	T.eq(j.goal()["text"], Journal.LATER[0]["text"], "who stays gets new goals")
	for goal in Journal.LATER + [Journal.LATER[-1]]:
		T.eq(j.record(goal["deed"], goal["need"]), ["later"] as Array[String], "%s can be done" % goal["deed"])
		T.eq(j.finish_later(), goal["reward"], "and is paid")
	T.eq(j.goal()["text"], Journal.LATER[-1]["text"], "the last one never ends")

	T.suite("trader")
	T.eq(j.record("gather:wood", 500).size(), 0, "a job that was not taken does not count")
	j.take_job()
	T.ok(not j.job_ready(), "a new job is not done")
	T.eq(j.record("gather:wood", 500), ["job"] as Array[String], "now it is")
	T.eq(j.job_count, 300, "and it counts no further")
	T.ok(j.finish_job().has("scrap"), "it is paid")
	T.ok(j.finish_job().is_empty(), "once")
	j.job = Journal.JOBS.size()
	T.eq(j.current_job()["id"], "wood", "the trader never runs out of work")
	j.job = 1
	j.take_job()
	j.record("kill:rabbit", 2)

	var copy := Journal.new()
	copy.load_data(JSON.parse_string(JSON.stringify(j.save_data())))
	T.eq(copy.save_data(), j.save_data(), "a save brings everything back")
	copy.load_data({"lesson": 999, "job": -4, "parts": ["wood", 7], "job_taken": "x"})
	T.eq(copy.parts.size(), 0, "a damaged save does no harm")
	for job in Journal.JOBS:
		j.load_data({"job": Journal.JOBS.find(job), "job_taken": true})
		j.record(job["deed"], job["need"])
		T.ok(j.job_ready(), "job %s can be done" % job["id"])
