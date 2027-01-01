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
}

## {action} becomes the key or phone button of that action.
const ABOUT := {
	"stone_hatchet": "يضاعف الخشب من كل ضربة على الشجرة",
	"stone_pickaxe": "يضاعف الحجر والحديد والكبريت",
	"hammer": "ترقية البيت وإصلاحه ({upgrade_build}) وهدمه ({demolish})",
	"torch": "تضيء طريقك تلقائيًا في الليل",
	"campfire": "تدفئك ليلًا وتعيد صحتك",
	"building_plan": "يفتح وضع البناء بزر {build_open}",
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
