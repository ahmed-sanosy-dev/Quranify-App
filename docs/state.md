# حالة البناء (state)

## compileSdk = 37

| البند | القيمة |
| --- | --- |
| التاريخ | ١٠ ديسمبر ٢٠٢٦ |
| التغيير | `compileSdk` في `android/app/build.gradle.kts` من `flutter.compileSdkVersion` (36) إلى 37 |
| السبب | `flutter_local_notifications` (FR-31) يُترجم ضد Android SDK 37، وبناء APK كان يتوقف عليها |
| هل المنصة حقيقية | نعم: `platforms;android-37.0` إصدار مستقر (revision 2) في `sdkmanager --list`، وليست preview |
| الأثر | بناء الويب غير متأثر؛ بناء APK يحتاج تنزيل منصة 37 (يعمله الـworkflow) |

## بناء APK على GitHub Actions

| البند | القيمة |
| --- | --- |
| الملف | `.github/workflows/android.yml` |
| متى يعمل | عند push على أي فرع يبدأ بـ`tarteel/`، أو يدويًا |
| ما ينتج | `flutter test` ثم `app-debug.apk` مرفوعًا كـartifact باسم `tarteel-debug-apk` |
| سبب وجوده | جهاز التاسك لا يستطيع بناء APK (رام 2 جيجا، Gradle daemon يُقتل)، وتجربة الويدجت تحتاج جهازًا حقيقيًا |
