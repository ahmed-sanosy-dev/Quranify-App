# ترتيل مقابل النسخة الأصلية (Skoon) — جرد ميزات وحالتها

الغرض: مستند واحد يوضّح كل ميزة موجودة في التطبيق الأصلي
(`m4hmoud-atef/Skoon-Flutter-Islamic-App`) وحالتها في ترتيل اليوم.
**لا كود ولا أصول منسوخة من Skoon** (المستودع بلا ملف ترخيص، والحقوق محفوظة
لمؤلفه)، والوصف هنا للميزات فقط.

الحالات: **موجودة** (تعمل بنفس الفكرة) · **بديل مختلف** (الفكرة موجودة بتنفيذ
ومصدر مختلفين) · **ناقصة** (غير موجودة الآن).

آخر مراجعة: ٢٤ ديسمبر ٢٠٢٦، بند بند على الكود في `lib/` (`pubspec` ١٫٠٫٢١+٤٣، وسم الإصدار `v1.0.37-test`).

| # | الميزة في Skoon | الحالة في ترتيل | فين في التطبيق |
|---|---|---|---|
| ١ | القرآن بالصفحات + خطوط صفحات (`features/QuranPages`) | **بديل مختلف** | ٦٠٤ صفحة نصية من مصحف Tanzil (CC BY 3.0): `lib/services/mushaf_pages.dart`، `lib/pages/mushaf_pages_page.dart`، `lib/pages/mushaf_surah_page.dart`، `lib/pages/mushaf_page.dart`. إطار الصفحة و«جزء N» ورقم الصفحة في `mushaf_pages_page.dart`. شكل المصحف المطبوع بخط الصفحات غير موجود (م٣، مفتوح) |
| ٢ | الصوتيات والقراء (`features/audiopage`) | **موجودة** | `lib/services/audio_handler.dart`، `lib/page_manager.dart`، `lib/pages/surah_page.dart`: قائمة تشغيل، تكرار، عشوائي، مؤقت نوم، إشعار بأزراره، و٢٤ قارئًا (`lib/consts/recitations.dart`) بروابط mp3quran (`lib/consts/mp3quran_reciters.dart`، `lib/services/tilawa_source.dart`)، مع بحث بالاسم العربي والإنجليزي (`lib/components/reciter_picker.dart`) |
| ٣ | الأذكار (`features/azkar`) | **موجودة** | `lib/pages/azkar_page.dart`، `lib/services/azkar_repository.dart`، `lib/services/azkar_progress.dart` |
| ٤ | السبحة (`features/sibha`) | **موجودة** | `lib/pages/tasbih_page.dart`، `lib/services/tasbih_state.dart` |
| ٥ | الحديث والأربعون حديثًا (`features/hadith`) | **موجودة** | `lib/pages/hadith_page.dart` + `lib/services/hadith_repository.dart` على `assets/hadith/hadith.json` (١٩١١ حديثًا: الأربعون النووية، الأربعون القدسية، موطأ مالك) من `fawazahmed0/hadith-api` بترخيص Unlicense. قائمة وبحث عربي بلا تشكيل وفلتر كتاب وصفحة حديث كامل، والكل يعمل بدون إنترنت |
| ٦ | القبلة (`features/qibla`) | **موجودة** | `lib/pages/qibla_page.dart` + `lib/services/qibla.dart` + `lib/services/compass.dart` على `sensors_plus`، بلا صلاحية موقع وبلا شبكة (١.٠.٨) |
| ٧ | أسماء الله الحسنى (`allah_names`) | **موجودة** | `lib/pages/asma_allah_page.dart` + `lib/consts/asma_allah.dart`: ٩٩ اسمًا بمعانيها مكتوبة لترتيل، بلا نقل من Skoon (١.٠.٨) |
| ٨ | الراديو (`radio_page`) | **موجودة** | `lib/pages/radio_page.dart` + `lib/consts/radio_stations.dart`: ١٧٧ إذاعة من `mp3quran.net/api/v3/radios`، بثّ مباشر بنفس مشغّل التطبيق (`playRadio` في `audio_handler.dart`)، فبيكمل في الخلفية بأزرار الإشعار |
| ٩ | التلفزيون والفيديوهات القصيرة (`live_tv`، `shortvideos`) | **بديل مختلف** | مفيش بثّ تلفزيون مباشر ولا فيديوهات قصيرة (حقوق البث مش محلولة). البديل: `lib/pages/videos_page.dart` + `lib/consts/video_lectures.dart`: ١١٤ تلاوة مرئية كاملة لكل سورة من `archive.org` بترخيص Public Domain Mark 1.0، بتُبثّ وتُشغَّل داخل التطبيق بـ`video_player` |
| ١٠ | التقويم الهجري (`calender`) | **موجودة** | `lib/services/hijri_date.dart` حساب جدولي على الجهاز + `lib/components/hijri_banner.dart` وتذكيرات المناسبات الهجرية (١.٠.٨) |
| ١١ | مواقيت الصلاة والأذان (`adhan` + `workmanager` + `periodic_alarm`) | **موجودة** | `lib/services/prayer_times.dart` على `adhan_dart` (MIT) بلا إنترنت، `lib/pages/prayer_times_page.dart` (المدينة، طريقة الحساب، المذهب، تشغيل تنبيه لكل صلاة)، `lib/services/adhan_scheduler.dart` (جدولة ٣ أيام مقدمًا بمعرّفات ثابتة)، ونغمات أذان مولّدة في `android/app/src/main/res/raw/` |
| ١٢ | الإشعارات الدورية (`notifications/logic`) | **موجودة** | `lib/pages/reminders_page.dart` + `lib/services/reminder_plan.dart` + `reminder_planner.dart` + `reminder_schedule.dart`: خمسة تذكيرات جاهزة وتذكيرات يكتبها المستخدم بأيام تكرار، منع تذكيرين بنفس الوقت والهدف، وترحيل تذكير الورد القديم مرة واحدة. صف «التذكير» في `lib/pages/settings_page.dart` مدخل للشاشة |
| ١٣ | الإعدادات والتخزين (Hive + BLoC) | **بديل مختلف** | إعداداتنا بـ`SharedPreferences` (`lib/services/shared_prefs.dart`) وحالة بـ`ChangeNotifier`/`Provider`؛ الفرق تقني لا يخص المستخدم |
| ١٤ | ترجمات واجهة ٩ لغات (`assets/translations`) | **بديل مختلف** | عربي وإنجليزي فقط (`lib/l10n/app_ar.arb`، `lib/l10n/app_en.arb`)؛ التوسّع لاحقًا لو طُلب |

## الخلاصة

- **موجودة (١٠):** الصوتيات والقراء، الأذكار، السبحة، الحديث، القبلة، أسماء الله الحسنى، الراديو، التقويم الهجري، مواقيت الصلاة والأذان، التذكيرات.
- **بديل مختلف (٤):** المصحف بالصفحات، التخزين/الإعدادات، اللغات، التلفزيون والفيديو (بديله تلاوات مرئية من أرشيف عام).
- **ناقصة (٠):** مفيش بند ناقص في الجرد الحالي.

البند الوحيد اللي لسه مش مطابق حرفيًا هو التلفزيون المباشر والفيديوهات القصيرة:
محتاج اتفاقية بثّ تلفزيوني، وهو خارج النطاق بقرار. البديل المنفَّذ تلاوات
مرئية كاملة من أرشيف الإنترنت بترخيص ملك عام.

## حالة الربط في التنقل (٢٤ ديسمبر ٢٠٢٦)

**قرار الأب:** «سطح موجود ومش مربوط ميتحسبش موجود». الجدول فوق بيقيس وجود
الكود، ومش بيقيس وصول المستخدم له. المراجعة دي كشفت الفرق: الشاشات دي
مكتوبة وشغالة في الاختبارات، **ومفيش زرار واحد في التطبيق بيوصلها**:

| الشاشة | الحالة |
|---|---|
| `TasbihPage` (السبحة) | مكتوبة، مش مربوطة |
| `RadioPage` (الراديو) | مكتوبة، مش مربوطة |
| `VideosPage` + `TilawaVideoPage` (التلاوات المرئية) | مكتوبة، مش مربوطة |
| `HadithPage` + `HadithDetailPage` (الحديث) | مكتوبة، مش مربوطة |
| `AsmaAllahPage` + `AsmaDetailPage` (أسماء الله) | مكتوبة، مش مربوطة |
| `AboutPage` («عن التطبيق») | مكتوبة، مش مربوطة |
| `HomeShellB` (هيكل رئيسية بديل) | مكتوبة، مش مربوطة |

يعني بنود الجدول فوق اللي بتقول **موجودة** على أساس الشاشات دي، حالتها
الحقيقية **«الكود موجود، المدخل ناقص»** لحد ما تتربط.

حارس آلي: `test/navigation_reachability_test.dart` بيبني رسم التنقل من
`lib/main.dart` وبيفشل لو ظهرت شاشة جديدة مش مربوطة، أو لو واحدة من القايمة
اتصلحت ولسه مكتوبة فيها.

**اتصلح في نفس اليوم:** `MushafSurahPage` (عرض نص السورة) بقت مربوطة من رأس
صفحة المصحف بزرار «عرض نص السورة»، ورجوع بـ«عرض الصفحات» — البند ٤ في عيوب
تجربة أحمد.
