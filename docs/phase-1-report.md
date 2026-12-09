# المرحلة 1 — تقرير الجزء الأول (بدون تغيير بصري)

تاريخ التنفيذ: 9 ديسمبر 2026. الفرع: tarteel/phase-0-baseline.

## ما نُفِّذ

### 1. توحيد معرّف الحزمة واسم التطبيق
- android/app/build.gradle.kts: `namespace` و`applicationId` صارا `com.tarteel.app` (كانا `com.alaksoftware.quranify2`).
- MainActivity نُقل من `android/app/src/main/kotlin/com/example/quranify/` إلى `android/app/src/main/kotlin/com/tarteel/app/` وبpackage `com.tarteel.app`، وحُذف المسار القديم.
- AndroidManifest: `android:label` صار «ترتيل» (كان Quranify).
- iOS: `PRODUCT_BUNDLE_IDENTIFIER` صار `com.tarteel.app` في 6 مواضع (كان `com.example.quranify` و`com.example.quranify.RunnerTests`)، و`CFBundleDisplayName` صار «ترتيل»، و`CFBundleName` صار `tarteel`.

### 2. تأسيس التعريب (l10n)
- pubspec.yaml: أُضيف `flutter_localizations` (من SDK) و`intl: any`، وفُعِّل `generate: true` في قسم flutter.
- l10n.yaml جديد: arb-dir `lib/l10n`، والقالب `app_ar.arb`، والإخراج إلى `lib/l10n`.
- lib/l10n/app_ar.arb وapp_en.arb: مفتاح `appTitle` وأسماء التبويبات الثلاثة (`tabListen`، `tabFavorites`، `tabSettings`).
- `flutter gen-l10n` أنتج `app_localizations.dart` و`app_localizations_ar.dart` و`app_localizations_en.dart` و`app_localizations.dart` في lib/l10n.
- lib/main.dart: `locale: const Locale('ar')`، و`supportedLocales` من المولَّد (ar وen)، و`localizationsDelegates` تضم المولَّد وMaterial وWidgets وCupertino.

### 3. RTL
- لا يوجد أي `TextDirection.` مكتوب يدويًا في lib (عدد المطابقات 0)، فالاتجاه يأتي من الـlocale عبر MaterialApp.
- لم يُغيَّر أي تصميم أو نص أو لون.

### 4. مكان القيم البصرية
- lib/themes/tarteel_tokens.dart: ملف توكنز جاهز بأسماء الرموز (surface، onSurface، accent) بدون أي قيمة، وغير موصول بالثيمات بعد. الألوان والخطوط والأيقونة وشاشة البداية لم تُلمس كما اتُّفق.

## بوابة الجودة

| الأمر | النتيجة |
| --- | --- |
| flutter pub get | نجح (exit 0)، ثانية واحدة، «Changed 2 dependencies!» |
| flutter gen-l10n | نجح، وأنتج أربعة ملفات في lib/l10n |
| flutter analyze | 36 ملاحظة، 0 أخطاء، 0 تحذيرات، 11.7 ثانية (كانت 33 قبل المرحلة). الثلاث الجديدة كلها `deprecated_member_use` معلوماتية على `GlobalMaterialLocalizations` و`GlobalCupertinoLocalizations` و`package:flutter/material.dart` في الملفات المضافة، وليست أخطاء |
| flutter build web | نجح (exit 0)، 67.5 ثانية، build/web = 71 ميجابايت، main.dart.js = 3,829,718 بايت |
| flutter test | ما زال يفشل بنفس سبب خط الأساس: الاختبار الافتراضي «Counter increments smoke test». مكانه المرحلة 5 |
| flutter build apk --debug | لم يكتمل — تفاصيل العائق أدناه |

## عائق بناء أندرويد في هذه البيئة

1. أول محاولة فشلت برسالة صريحة: «Your project's Android Gradle Plugin version (9.1.0) is lower than Flutter's minimum supported version of Android Gradle Plugin version 9.1.1». رُفع AGP في android/settings.gradle.kts إلى 9.1.1.
2. بعد الرفع نُزِّل NDK 30 المطلوب، ثم فشل البناء بـ«Gradle build daemon disappeared unexpectedly».
3. السبب المقاس: الجهاز فيه 1 جيجابايت ذاكرة إجمالية، وandroid/gradle.properties يطلب `org.gradle.jvmargs=-Xmx8G`، فالعملية تُقتل. لم أخفّض الذاكرة في gradle.properties لأن ذلك يخفي عائقًا حقيقيًا وقد ينتج بناء غير موثوق.

## ما لم يُنفَّذ في هذا الجزء

- الألوان والخطوط والأيقونة وشاشة البداية: مؤجَّلة بطلب صريح حتى يختار أحمد اتجاهًا بصريًا.
- أي تغيير في نصوص الشاشات الظاهرة أو التصميم.
- بناء APK: يحتاج بيئة بذاكرة أكبر.

---

# المرحلة 1 — تقرير الجزء الثاني (تنفيذ هوية «سكينة»)

تاريخ التنفيذ: 9 ديسمبر 2026. الفرع: tarteel/phase-0-baseline.

اختيار أحمد للاتجاه البصري وصل في 9 ديسمبر 2026 («سكينة»)، والموك-أب المرفق هو المرجع المعتمد. الأيقونة وشاشة البداية لم تُلمسا بطلبه.

## 1. القيم البصرية في مكان واحد
- lib/themes/tarteel_tokens.dart: صار يحمل اللوحة كاملة. نهاري: خلفية #F1EADC، سطح #F8F7EF، نص #12222E، ثانوي #54626D، لمسة #1C6B66. ليلي: خلفية #0B141B، سطح #121E27، نص #EDE6D8، ثانوي #96A8A5، لمسة #6FBDB3. ومعها اسمَا الخطين، ومدة الحركة 240ms بمنحنى `easeInOut` بدون ارتداد، والمسافات وأنصاف الأقطار وظل البطاقة.
- lib/themes/tarteel_theme.dart (جديد): يبني `ThemeData` من اللوحة، ويُستخدم للثيمين معًا، فلا تتكرر أي قيمة.
- lib/themes/light_mode.dart وdark_mode.dart: صارا سطرين يقرآن من `buildTarteelTheme`. الواجهة القديمة (surface/primary/secondary/onPrimary/inversePrimary) محفوظة كما هي حتى لا يتغير سلوك أي شاشة، لكن بقيم «سكينة».

## 2. الخطوط
- ستة ملفات في assets/fonts: ReemKufi-Regular/Medium/Bold وIBMPlexSansArabic-Regular/Medium/SemiBold، وكلها OFL 1.1 ومعها نص الرخصة. مسجَّلة في docs/asset-register.md بمصادرها وتاريخ التحقق.
- pubspec.yaml: قسم `fonts` يعلن العائلتين بأوزانها، فالخطوط تُحزَم داخل التطبيق وتعمل بدون إنترنت.
- `GoogleFonts.bodoniModa` أُزيل من شاشات الموك-أب (قائمة السور، البطاقات، بطاقة آخر ما شُغّل، أيقونة السورة) واستُبدل بخط العناوين المضمّن. `GoogleFonts.trispace` باقٍ في نافذة مؤقّت النوم لأنها ليست في الموك-أب، ومسجَّل كبند لاحق.

## 3. استبدال الألوان المباشرة
لم يبقَ أي استخدام لـ`Colors.` في شاشات الموك-أب ومكوّناتها إلا `Colors.transparent`:
- surah_tile.dart: شارة قائمة التشغيل وزر السحب الجانبي والرقم صارت من `colorScheme`، وبطاقة السورة تأخذ سطح اللوحة.
- surah_icon.dart: حالات الدائرة (مختارة / قائمة تشغيل / مفضلة) صارت لمسةً بدرجات مختلفة وسطحًا، بدل الأزرق والأخضر والأحمر.
- recently_played_card.dart: حدود وبطاقة وخطوط من اللوحة.
- neu_box.dart: حدّ الصندوق من `outlineVariant` بدل الأبيض الشفاف.
- settings_page.dart: صفوف الإعدادات وحدودها ومسافاتها من التوكنز، ومفتاح الوضع الليلي صار بلمسة اللوحة بدل أخضر iOS الافتراضي.
- modal_sheet_player.dart: شريط التقدم واسم القارئ من اللوحة.
- main.dart: ظل الجولة التعريفية صار `TarteelTokens.dark.background` بدل البنفسجي.

## 4. الحركة
- انتقالات الشاشات صارت تلاشيًا بمدة 240ms ومنحنى بدون ارتداد: `TarteelFadeTransitionsBuilder` في الثيم لكل المنصات، والانتقالان اليدويان (من قائمة السور إلى المشغل، ومن المشغل المصغّر إلى المشغل الكامل) صارا `FadeTransition` بنفس المدة بدل الانزلاق الرأسي.

## بوابة الجودة

| الأمر | النتيجة |
| --- | --- |
| flutter pub get | نجح (exit 0) |
| flutter gen-l10n | نجح |
| flutter analyze --no-fatal-infos | 38 ملاحظة، 0 أخطاء، 0 تحذيرات، 14.3 ثانية. الملاحظتان الزائدتان على 36 هما `package:flutter/material.dart` deprecated في الملفين الجديدين، وهي معلوماتية ومطابقة لما هو قائم في بقية المشروع |
| flutter test | ما زال يفشل بنفس سبب خط الأساس: الاختبار الافتراضي «Counter increments smoke test». مكانه المرحلة 5 |
| flutter build web | نجح (exit 0)، 89.6 ثانية، build/web = 72 ميجابايت، main.dart.js = 3,831,720 بايت |
| flutter build apk --debug | على GitHub Actions فقط. التشغيل الأول والثاني فشلا (analyze ثم NDK)، والثالث نجح وأنتج `tarteel-debug-apk` بحجم 116,957,806 بايت |

## التحقق البصري
بُني الوضعان وروعِدا في متصفح فعلي (headless Chrome) على مقاس 420×900: الوضع الليلي يظهر بخلفية #0B141B ولمسة #6FBDB3، والنهاري بخلفية #F1EADC ولمسة #1C6B66، والعناوين وأسماء السور بخط Reem Kufi والنصوص بخط IBM Plex Sans Arabic. الصور محفوظة عندي ومُرسَلة مع التقرير.

## ملاحظات مفتوحة
1. الاتجاه لا يحدد لون تنبيه أو خطأ، فحقل `error` في الثيم مربوط الآن بلون اللمسة. زر «حذف الكل» في صفحة السورة ما زال `Colors.red` لأنه إجراء تدميري وليس في الموك-أب. يحتاج قرار لون تنبيه من أحمد.
2. `GoogleFonts.trispace` في نافذة مؤقّت النوم لم يُستبدل (ليست في الموك-أب)، وقد يفشل تحميله بدون إنترنت. مرشَّح للمرحلة 5.
3. أيقونة السورة في العرض الشبكي (غير الظاهر في الموك-أب) بقيت بتخطيطها القديم، وتغيّرت ألوانها فقط.
