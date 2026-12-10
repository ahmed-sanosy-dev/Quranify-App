# ترتيل مقابل النسخة الأصلية (Skoon) — جرد ميزات وحالتها

الغرض: مستند واحد يوضّح كل ميزة موجودة في التطبيق الأصلي
(`m4hmoud-atef/Skoon-Flutter-Islamic-App`) وحالتها في ترتيل اليوم.
**لا كود ولا أصول منسوخة من Skoon** (المستودع بلا ملف ترخيص، والحقوق محفوظة
لمؤلفه)، والوصف هنا للميزات فقط.

الحالات: **موجودة** (تعمل بنفس الفكرة) · **بديل مختلف** (الفكرة موجودة بتنفيذ
ومصدر مختلفين) · **ناقصة** (غير موجودة الآن).

آخر مراجعة: ١٠ ديسمبر ٢٠٢٦، بند بند على الكود في `lib/` (v1.0.7).

| # | الميزة في Skoon | الحالة في ترتيل | فين في التطبيق |
|---|---|---|---|
| ١ | القرآن بالصفحات + خطوط صفحات (`features/QuranPages`) | **بديل مختلف** | ٦٠٤ صفحة نصية من مصحف Tanzil (CC BY 3.0): `lib/services/mushaf_pages.dart`، `lib/pages/mushaf_pages_page.dart`، `lib/pages/mushaf_surah_page.dart`، `lib/pages/mushaf_page.dart`. إطار الصفحة و«جزء N» ورقم الصفحة في `mushaf_pages_page.dart`. شكل المصحف المطبوع بخط الصفحات غير موجود (م٣، مفتوح) |
| ٢ | الصوتيات والقراء (`features/audiopage`) | **موجودة** | `lib/services/audio_handler.dart`، `lib/page_manager.dart`، `lib/pages/surah_page.dart`: قائمة تشغيل، تكرار، عشوائي، مؤقت نوم، إشعار بأزراره، و٢٤ قارئًا (`lib/consts/recitations.dart`) بروابط mp3quran (`lib/consts/mp3quran_reciters.dart`، `lib/services/tilawa_source.dart`)، مع بحث بالاسم العربي والإنجليزي (`lib/components/reciter_picker.dart`) |
| ٣ | الأذكار (`features/azkar`) | **موجودة** | `lib/pages/azkar_page.dart`، `lib/services/azkar_repository.dart`، `lib/services/azkar_progress.dart` |
| ٤ | السبحة (`features/sibha`) | **موجودة** | `lib/pages/tasbih_page.dart`، `lib/services/tasbih_state.dart` |
| ٥ | الحديث والأربعون حديثًا (`features/hadith`) | **ناقصة** | لا يوجد قسم حديث في `lib/pages/` ولا مصدر نصوص. لو طُلب: `fawazahmed0/hadith-api` (Unlicense) بنصوص تُراجع قبل التضمين |
| ٦ | القبلة (`features/qibla`) | **ناقصة** | لا شاشة قبلة ولا استخدام لـ`sensors_plus` في الكود. التنفيذ النظيف: دائرة عظمى نحو الكعبة + `sensors_plus` الموجود في `pubspec.yaml` |
| ٧ | أسماء الله الحسنى (`allah_names`) | **ناقصة** | لا شاشة ولا أصل بيانات. تُؤخذ من مصدر موثّق الترخيص لا من Skoon |
| ٨ | الراديو (`radio_page`) | **ناقصة** | لا صفحة راديو ولا مصدر بث. المرشّح: إذاعات mp3quran الرسمية بعد قراءة شروط الواجهة |
| ٩ | التلفزيون والفيديوهات القصيرة (`live_tv`، `shortvideos`) | **ناقصة** | خارج النطاق حاليًا (حقوق بث وفيديو) |
| ١٠ | التقويم الهجري (`calender`) | **ناقصة** | لا تاريخ هجري في أي شاشة (لا `hijri` في `pubspec.yaml` ولا حساب في `lib/`). التنفيذ: حساب أم القرى مدمج أو حزمة `hijri` بعد التحقق من رخصتها |
| ١١ | مواقيت الصلاة والأذان (`adhan` + `workmanager` + `periodic_alarm`) | **موجودة** | `lib/services/prayer_times.dart` على `adhan_dart` (MIT) بلا إنترنت، `lib/pages/prayer_times_page.dart` (المدينة، طريقة الحساب، المذهب، تشغيل تنبيه لكل صلاة)، `lib/services/adhan_scheduler.dart` (جدولة ٣ أيام مقدمًا بمعرّفات ثابتة)، ونغمات أذان مولّدة في `android/app/src/main/res/raw/` |
| ١٢ | الإشعارات الدورية (`notifications/logic`) | **موجودة** | `lib/pages/reminders_page.dart` + `lib/services/reminder_plan.dart` + `reminder_planner.dart` + `reminder_schedule.dart`: خمسة تذكيرات جاهزة وتذكيرات يكتبها المستخدم بأيام تكرار، منع تذكيرين بنفس الوقت والهدف، وترحيل تذكير الورد القديم مرة واحدة. صف «التذكير» في `lib/pages/settings_page.dart` مدخل للشاشة |
| ١٣ | الإعدادات والتخزين (Hive + BLoC) | **بديل مختلف** | إعداداتنا بـ`SharedPreferences` (`lib/services/shared_prefs.dart`) وحالة بـ`ChangeNotifier`/`Provider`؛ الفرق تقني لا يخص المستخدم |
| ١٤ | ترجمات واجهة ٩ لغات (`assets/translations`) | **بديل مختلف** | عربي وإنجليزي فقط (`lib/l10n/app_ar.arb`، `lib/l10n/app_en.arb`)؛ التوسّع لاحقًا لو طُلب |

## الخلاصة

- **موجودة (٥):** الأذكار، السبحة، الصوتيات والقراء، مواقيت الصلاة والأذان، التذكيرات.
- **بديل مختلف (٣):** المصحف بالصفحات، التخزين/الإعدادات، اللغات.
- **ناقصة (٦):** الحديث، القبلة، أسماء الله الحسنى، الراديو، التلفزيون والفيديو، التقويم الهجري.

الست الناقصة كلها لها طريق نظيف بلا نسخ: إما حساب/نص من مصدر مرخّص
(القبلة، الهجري)، أو محتوى من مصدر حر موثّق (الحديث، الأسماء، الراديو)،
أو خارج النطاق بقرار (الفيديو).
