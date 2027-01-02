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
	"arrow": "سهم", "bolt": "سهم حديدي", "club": "هراوة", "sword": "سيف", "crossbow": "قوس ونشاب", "shield": "درع",
	"iron_axe": "فأس حديدي", "iron_pickaxe": "معول حديدي", "cloth_suit": "ثياب قماش", "leather_suit": "ثياب جلد",
	"winter_coat": "معطف شتوي", "metal_armor": "درع معدني كامل", "bed": "سرير", "workbench": "طاولة عمل", "anvil": "سندان",
	"cooking_pot": "قدر طبخ", "drying_rack": "مجفف لحم", "rain_collector": "جامع مطر", "farm": "مزرعة", "palisade": "سور خشبي",
	"gate": "بوابة", "watchtower": "برج مراقبة", "spikes": "أشواك خشبية", "bridge": "جسر", "map": "خريطة", "compass": "بوصلة",
	"feather": "ريش", "seeds": "بذور", "egg": "بيض", "fried_egg": "بيض مقلي", "jerky": "قديد", "carrot": "جزر", "stew": "حساء",
	"radio_cable": "سلك الراديو", "generator": "المولّد", "amplifier": "مكبّر الإشارة",
	"rock": "حجر اليد", "ammo": "رصاص", "fuse": "فيوز", "green_card": "البطاقة الخضراء", "blue_card": "البطاقة الزرقاء",
	"hazmat_suit": "بدلة واقية",
}

## {action} becomes the key or phone button of that action.
const ABOUT := {
	"rock": "تضرب به أول الأمر. اختر خانته مرة ثانية لتفرغ يدك",
	"pistol": "يصيب من بعيد فورًا: ضرر 45",
	"ammo": "للمسدس",
	"fuse": "يعيد الكهرباء إلى باب مغلق",
	"green_card": "تفتح المخزن المغلق مع فيوز",
	"blue_card": "تفتح المختبر مع فيوز",
	"hazmat_suit": "لا يدخلها الإشعاع. البسها في المختبر",
	"pipe": "لصنع المسدس",
	"spring": "لصنع المسدس",
	"stone_hatchet": "أمسكه لتجمع ضعف الخشب من الشجر",
	"stone_pickaxe": "أمسكه لتجمع ضعف الحجر والخام",
	"hammer": "ترقية البيت وإصلاحه ({upgrade_build}) وهدمه ({demolish})",
	"torch": "تضيء طريقك تلقائيًا في الليل",
	"campfire": "تدفئك ليلًا وتعيد صحتك",
	"building_plan": "أمسكه لتبني، أو اضغط {build_open}",
	"wooden_door": "علّقه على مدخل باب بزر التفاعل",
	"bandage": "يعيد 25 صحة ويوقف النزيف",
	"syringe": "تعيد 50 صحة فورًا",
	"wooden_box": "12 خانة لتخزين أغراضك",
	"spear": "تصيب من بعيد: ضرر 30",
	"club": "ثقيلة وقوية: ضرر 30",
	"bow": "استمر بالضغط لتشد السهم، ثم اترك: ضرر 40",
	"crossbow": "تطلق فورًا لكنها بطيئة: ضرر 70",
	"machete": "سريع وحاد: ضرر 40",
	"sword": "أقوى سلاح قريب: ضرر 50",
	"arrow": "للقوس. كثير منها تسترجعه من الأرض",
	"bolt": "للقوس والنشاب",
	"shield": "يصد 60% من الضربات التي أمامك",
	"iron_axe": "ثلاثة أضعاف الخشب، وسلاح جيد",
	"iron_pickaxe": "ثلاثة أضعاف الحجر، ويكسر المعدن القوي",
	"cloth_suit": "حماية 5% ودفء قليل",
	"leather_suit": "حماية 20% ودفء جيد",
	"winter_coat": "أفضل ثياب للثلج، وحماية 10%",
	"metal_armor": "حماية 45% لكنه يبطئك",
	"bed": "تعود إليه إذا متّ، وتنام فيه ليلًا",
	"workbench": "لصنع أدوات الحديد والأسلحة قربها",
	"anvil": "لصنع السيف والدرع المعدني قربه",
	"furnace": "يصهر خام الحديد إلى قطع معدن",
	"cooking_pot": "حساء يشبع ويشفي",
	"drying_rack": "يحوّل اللحم إلى قديد لا يفسد",
	"rain_collector": "يجمع ماء الشرب، وأسرع في المطر",
	"farm": "تزرع فيها الجزر",
	"palisade": "يتصل بآخر سور. {turn_piece} للزاوية",
	"gate": "باب واسع للسور",
	"watchtower": "اصعد لترى من بعيد وتطلق السهام",
	"spikes": "تجرح كل من يلمسها",
	"bridge": "للعبور فوق الماء",
	"map": "افتحها: {open_map}",
	"compass": "تظهر الاتجاهات أعلى الشاشة",
	"seeds": "ضعها في المزرعة مع الماء",
	"raw_meat": "اطبخه على النار أولًا، ويفسد بسرعة",
	"jerky": "لا يفسد أبدًا",
	"hqm": "للسيف والدرع المعدني",
	"leather": "من الحيوانات، لصنع الثياب",
	"feather": "من الدجاج، لصنع السهام",
}

const TIERS := {"Twig": "أغصان", "Wood": "خشب", "Stone": "حجر", "SheetMetal": "صفيح", "Armored": "مصفّح"}


static func item(id: String) -> String:
	return TranslationServer.translate(ITEMS.get(id, id))


static func about(id: String) -> String:
	return with_keys(TranslationServer.translate(ABOUT.get(id, "")) if ABOUT.has(id) else "")


## Replaces {action} by the key or button the player uses for it.
static func with_keys(text: String) -> String:
	for action in Controls.ACTIONS:
		text = text.replace("{%s}" % action, Controls.hint(action))
	return text


static func cost(items: Dictionary) -> String:
	var parts: PackedStringArray = []
	for id in items:
		parts.append("%d %s" % [items[id], item(id)])
	return " + ".join(parts)
