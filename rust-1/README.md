# جزيرة النجاة — Survival Island

لعبة نجاة ثلاثية الأبعاد بمحرك Godot 4.7.1، بالعربية والإنجليزية، بالفأرة أو اللمس أو يد التحكم.

تتحطم سفينتك على جزيرة. تجمع وتصنع وتبني، تصمد أمام الذئاب والغزاة ليلًا، ثم تجد قطع
الراديو الثلاث وتصلح البرج وتطلب النجدة.

تبدأ بحجر في الخانة الأولى من الشريط السفلي. اضغط رقم الخانة مرة ثانية لتفرغ يدك.

الطريق إلى أفضل الغنائم: صندوق محطة الوقود (بطاقة خضراء وفيوز) ← المخزن المغلق (بطاقة زرقاء
وفيوز وبدلة واقية) ← المختبر، وفيه إشعاع وحراس مسلحون.

## التشغيل والاختبار

```bash
godot --path rust-1                       # اللعبة
godot --headless --path rust-1 --import   # مرة واحدة بعد التنزيل
godot --headless --path rust-1 --script res://tests/run_tests.gd
godot --headless --path rust-1 --script res://tests/smoke_test.gd
godot --headless --fixed-fps 60 --path rust-1 --script res://tests/play_test.gd
godot --headless --fixed-fps 60 --path rust-1 --script res://tests/adventure_test.gd
```

## التصدير

يحتاج قوالب التصدير (Editor ← Manage Export Templates). المجلد يجب أن يكون موجودًا.

```bash
godot --headless --path rust-1 --export-release "Web" /path/web/index.html
godot --headless --path rust-1 --export-release "Windows" /path/SurvivalIsland.exe
godot --headless --path rust-1 --export-release "Android" /path/game.apk
```

نسخة المتصفح بلا خيوط (threads)، فتعمل على أي موقع ألعاب دون ترويسات خاصة.

## أين أجد ماذا

| المجلد | ما فيه |
|---|---|
| `scripts/core/` | القواعد والأرقام بلا مشاهد: الحيوانات، الأسلحة، الثياب، الصنع، المهام، الحفظ |
| `scripts/world/` | ما يقف أو يمشي في العالم |
| `scripts/player/` | اللاعب والقتال والبناء |
| `scripts/ui/` | الشاشات والأصوات والإعدادات |
| `scripts/art/` | كل النماذج، مرسومة بالشيفرة |
| `data/seed/` | بيانات مشتركة مع نسخة Unity، ويجب أن تبقى مطابقة لها |
| `data/island/` | بيانات هذه اللعبة وحدها، و`en.json` للترجمة |
| `tools/make_sounds.py` | يولّد كل الأصوات والموسيقى |

النص العربي في الشيفرة هو مفتاح الترجمة. كل نص جديد يحتاج سطرًا في `data/island/en.json`،
و`tests/test_texts.gd` يفشل إذا نُسي.
