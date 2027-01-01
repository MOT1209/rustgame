class_name QuestList
extends RefCounted
## What a new player does first, one goal after the other. Each goal looks at
## the state of the game, so an old save skips what is already done.

## [text, place to show on the screen or ""]
const GOALS := [
	["اجمع 100 خشب من الأشجار", ""],
	["اجمع 100 حجر من الصخور", ""],
	["اصنع فأسًا حجريًا وأمسكه", ""],
	["اصنع نار مخيم وضعها قبل الليل", ""],
	["اصنع مخطط بناء وضع أول أساس", ""],
	["أكمل بيتك: 4 جدران وسقف أو أرضية فوقها", ""],
	["اصنع سريرًا واجعله مكان عودتك", ""],
	["اصطد حيوانًا بالرمح أو القوس", ""],
	["البس 3 قطع من الملابس", ""],
	["اصنع فرنًا وضعه", ""],
	["اصهر 100 قطعة معدن", ""],
	["ضع طاولة عمل 1", ""],
	["ابحث عن البطاقة الخضراء في محطة الوقود", "station"],
	["افتح محطة الإرسال وخذ البطاقة الزرقاء", "relay"],
	["ضع طاولة عمل 2", ""],
	["افتح المختبر وخذ المعدن القوي. الإشعاع خطير!", "lab"],
]


## `facts`: what the world knows (see scripts/world/quest_log.gd).
static func is_done(step: int, facts: Dictionary) -> bool:
	match step:
		0: return facts["wood"] >= 100
		1: return facts["stone"] >= 100
		2: return facts["hand"] in ["stone_hatchet", "metal_hatchet"]
		3: return facts["kinds"].has("Bonfire")
		4: return facts["pieces"].get("foundation", 0) + facts["pieces"].get("corner", 0) > 0
		5:
			var walls := 0
			for id in BuildRules.WALLS:
				walls += facts["pieces"].get(id, 0)
			return walls >= 4 and facts["pieces"].get("roof", 0) + facts["pieces"].get("floor", 0) > 0
		6: return facts["home"]
		7: return facts["kills"] > 0
		8: return facts["worn"] >= 3
		9: return facts["kinds"].has("furnace")
		10: return facts["frag"] >= 100
		11: return facts["kinds"].has("workbench") or facts["kinds"].has("workbench2")
		12: return facts["green"] or facts["blue"]
		13: return facts["blue"]
		14: return facts["kinds"].has("workbench2")
		15: return facts["hqm"] >= 10
	return false
