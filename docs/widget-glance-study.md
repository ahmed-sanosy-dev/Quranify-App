# دراسة: تحويل ودجت ترتيل من RemoteViews إلى Jetpack Glance

> دراسة تقنية فقط — **مفيش تنفيذ**. الشكل النهائي بيتحدد من سبيت التصميم.

## الحالة الحالية (مقاسة من الريبو)

- الودجت مكتوب Kotlin + RemoteViews بالكامل: `TarteelWidgetProvider.kt` +
  `res/layout/tarteel_widget*.xml` + `res/xml/tarteel_widget_info.xml`.
- الجسر بين Dart والـnative قناتنا الخاصة: `MethodChannel('tarteel/widget')`
  (`lib/services/home_widget.dart`) بطرق `refresh` · `updatePrayer` ·
  `takePendingVerse` · `isSupported`.
- **حزمة `home_widget` مش موجودة في `pubspec.yaml`** (مفيش أي أثر لها في
  `pubspec.lock`)، فمفيش أي API خارجي هيتأثر بالتحويل.
- `minSdk = flutter.minSdkVersion` = **24** (`FlutterExtension.kt` في Flutter
  3.50.3). `compileSdk = 37`، Kotlin `jvmTarget = 17`، **مفيش Compose** في
  موديول أندرويد دلوقتي.

## اللي هيترتب على Glance

| البند | الأثر |
| --- | --- |
| الحد الأدنى لأندرويد | **ما بيتغيّرش**: Glance 1.2.0 افتراضيه `minSdk 23`، وإحنا على 24. |
| بناء الموديول | لازم يتفعّل الـCompose compiler: `buildFeatures { compose true }` + إضافة `org.jetbrains.kotlin.plugin.compose` (Kotlin 2.x). ده بيطوّل بناء الـrelease شوية وبيزوّد استهلاك الذاكرة على الـrunner. |
| الحجم | `glance-appwidget` بيجرّ معاه `compose.runtime` + `ui-graphics` + `ui-unit` + `androidx.datastore` + protobuf (Apache 2.0 كلها). زيادة متوقعة في حجم الـAPK — تتقاس بعد التنفيذ، مش قبل. |
| الجسر مع Dart | **ما بيتغيّرش**: نفس اسم القناة ونفس الطرق. اللي بيتغيّر هو طبقة الرسم بس (`provideGlance` بدل `buildViews`). |
| العدّاد الحيّ | Glance مبيعرضش `Chronometer` جاهز؛ الطريق هو `AndroidRemoteViews` (interop موجود في المكتبة) جواه Chronometer، أو تحديث دوري بـWorkManager. القرار بيتاخد مع سبيت التصميم. |
| أحجام الودجت | `SizeMode.Responsive`/`Exact` بتخلي ٤×٢ و٢×٢ تخطيطين في نفس الكلاس بدل اختيار layout يدوي من `AppWidgetManager`. |
| الاختبار | Glance عنده مكتبة اختبار من غير UIAutomator (`glance-appwidget-testing`) — تفيد في golden-like checks، لكن الصور الحقيقية لسه محتاجة جهاز. |

## بديل أقل تكلفة

الإبقاء على RemoteViews وتصميم التخطيطات من جديد (نفس اللي اتعمل مؤقتًا في
فرع `wip/widget-prayer-data`): صفر اعتماديات جديدة، صفر Compose compiler،
ونفس القدرة على العدّاد (`Chronometer` أصلي) والتظليل. الفرق إن تخطيطات
Glance أسهل في التنسيق والثيمات، لكن RemoteViews كفاية لودجت مواقيت.

## المصادر

- Glance releases (أحدث مستقر 1.2.0، وافتراضي `minSdk` بقى 23 في 1.2.0-beta01):
  https://developer.android.com/jetpack/androidx/releases/glance
- Glance setup (Compose compiler مطلوب):
  https://developer.android.com/develop/ui/compose/glance/setup
- إنشاء ودجت بـGlance (`AndroidRemoteViews`، `SizeMode`):
  https://developer.android.com/develop/ui/compose/glance/create-app-widget
- اعتماديات `glance-appwidget` (Apache 2.0):
  https://mvnrepository.com/artifact/androidx.glance/glance-appwidget/1.1.1/dependencies
