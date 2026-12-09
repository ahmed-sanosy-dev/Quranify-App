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
