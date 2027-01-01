class_name Texts
extends RefCounted
## The Arabic names of items and tiers. The shared seed data only has English.

const ITEMS := {
	"wood": "خشب", "stone": "حجر", "iron": "خام الحديد", "sulfur": "كبريت", "hqm": "معدن قوي",
	"frag": "قطع معدن", "lgf": "وقود", "cloth": "قماش", "leather": "جلد", "scrap": "خردة",
	"gear_comp": "تروس", "pipe": "أنبوب معدني", "spring": "نابض", "sewing": "عدة خياطة",
	"stone_hatchet": "فأس حجري", "stone_pickaxe": "معول حجري", "hammer": "مطرقة", "torch": "شعلة",
	"spear": "رمح", "machete": "ساطور", "bow": "قوس", "pistol": "مسدس", "ak47": "بندقية",
	"furnace": "فرن", "campfire": "نار مخيم", "building_plan": "مخطط بناء", "lock": "قفل",
	"bandage": "ضماد", "syringe": "حقنة طبية", "wooden_door": "باب خشبي", "codelock": "قفل برمز",
	"wooden_box": "صندوق", "berry": "توت", "raw_meat": "لحم نيء", "cooked_meat": "لحم مطبوخ",
	"canned_food": "طعام معلّب", "water": "ماء", "backpack": "حقيبة ظهر", "tent": "خيمة",
	"metal_hatchet": "فأس معدني", "metal_pickaxe": "معول معدني", "arrow": "سهم", "ammo": "رصاص",
	"workbench": "طاولة عمل 1", "workbench2": "طاولة عمل 2", "research_table": "طاولة بحث", "bed": "سرير",
	"shelf": "رف", "lantern": "فانوس", "rug": "سجادة", "garage_door": "باب كراج", "high_fence": "سور عالٍ",
	"fence_gate": "بوابة سور", "green_card": "بطاقة خضراء", "blue_card": "بطاقة زرقاء", "fuse": "فيوز",
	"cloth_cap": "قبعة قماش", "cloth_shirt": "قميص قماش", "cloth_pants": "بنطال قماش", "bandana": "لثام",
	"wolf_hood": "غطاء رأس ذئب", "hide_vest": "سترة جلد", "hide_pants": "بنطال جلد",
	"leather_gloves": "قفازات جلد", "leather_boots": "حذاء جلد", "metal_mask": "قناع معدني",
	"metal_plate": "درع معدني", "hazmat": "بدلة إشعاع",
}

## {action} becomes the key or phone button of that action.
const ABOUT := {
	"stone_hatchet": "أمسكه لتجمع ضعف الخشب من الشجر",
	"stone_pickaxe": "أمسكه لتجمع ضعف الحجر والخام",
	"hammer": "ترقية البيت وإصلاحه ({upgrade_build}) وهدمه ({demolish})",
	"torch": "تضيء طريقك تلقائيًا في الليل",
	"campfire": "تدفئك وتطبخ اللحم. ضع فيها خشبًا",
	"furnace": "يحوّل خام الحديد إلى قطع معدن",
	"workbench": "قف قربها لتصنع أدوات معدنية",
	"workbench2": "لأقوى الأسلحة والدروع",
	"research_table": "ادفع خردة لتتعلم وصفات جديدة",
	"metal_hatchet": "أسرع أداة للخشب", "metal_pickaxe": "أسرع أداة للحجر، ويجد المعدن القوي",
	"spear": "طعن قريب، والزر الأيمن للرمي", "bow": "استمر بالضغط لتشد السهم",
	"machete": "ضرب سريع وقريب", "pistol": "قوي وسريع ويحتاج رصاصًا", "arrow": "ذخيرة القوس", "ammo": "ذخيرة المسدس",
	"bed": "تعود إليه بعد الموت", "shelf": "24 خانة لأغراضك", "lantern": "يضيء بيتك ليلًا", "rug": "ترتاح عليها وتتعافى",
	"garage_door": "علّقه على مدخل كراج", "high_fence": "يحمي أرضك من الحيوانات", "fence_gate": "مدخل في السور",
	"green_card": "تفتح باب محطة الإرسال", "blue_card": "تفتح باب المختبر", "fuse": "يشغّل قارئ البطاقات",
	"frag": "من الفرن: خام الحديد + خشب", "hqm": "من المختبر أو بالمعول المعدني", "scrap": "من البراميل والصناديق، للبحث",
	"raw_meat": "اطبخه على النار أولًا", "hazmat": "يحميك من الإشعاع",
	"building_plan": "أمسكه لتبني، أو اضغط {build_open}",
	"wooden_door": "علّقه على مدخل باب بزر التفاعل",
	"bandage": "يعيد 25 صحة ويوقف النزيف",
	"syringe": "تعيد 50 صحة فورًا",
	"wooden_box": "12 خانة لتخزين أغراضك",
}

const TIERS := {"Twig": "أغصان", "Wood": "خشب", "Stone": "حجر", "SheetMetal": "صفيح", "Armored": "مصفّح"}


static func item(id: String) -> String:
	return ITEMS.get(id, id)


static func about(id: String) -> String:
	var text: String = ABOUT.get(id, "")
	for action in Controls.ACTIONS:
		text = text.replace("{%s}" % action, Controls.hint(action))
	return text


static func cost(items: Dictionary) -> String:
	var parts: PackedStringArray = []
	for id in items:
		parts.append("%d %s" % [items[id], item(id)])
	return " + ".join(parts)
