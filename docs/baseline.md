# خط الأساس — المرحلة 0

تاريخ التنفيذ: 9 ديسمبر 2026.
الغرض: تسجيل حالة الريبو بالأرقام قبل أي تعديل، حتى يظهر أي كسر فورًا. لا تغيير في أي ملف تحت lib أو android أو ios في هذه المرحلة.

## البيئة

| البند | القيمة |
| --- | --- |
| Flutter | 3.50.2 stable (framework revision 7ba05ddf9b) |
| Dart | 3.14.2 stable (linux_x64) |
| DevTools | 2.61.0 |
| JDK | Temurin 17.0.21.1+2 |
| Android SDK | غير مثبَّت (flutter doctor: Unable to locate Android SDK) |
| Chrome | متاح (Google Chrome 157.0.8103.78) |
| نظام التشغيل | Ubuntu 22.04.5 LTS، linux_x64 |
| Android Gradle Plugin | 9.1.0 |
| Kotlin | 2.4.0 |
| Gradle wrapper | 9.3.1 |
| jvmTarget | JVM_17 |
| NDK | 30.0.14904198 |

## نقطة البداية

- الفرع: main، HEAD = 35b70d95852bc270b536ec0fb74c4e94e1f50326
- تاريخ آخر commit: 23 أغسطس 2026
- شجرة العمل قبل التشغيل: نظيفة (0 ملف معدَّل)
- 33 ملف Dart داخل lib، و5,109 سطر، وملف اختبار واحد (test/widget_test.dart)
- حجم المستودع مع .git: 41 ميجابايت. assets: 37 ميجابايت، منها assets/audio 17 ميجابايت وassets/animations 8 ميجابايت

## نتائج بوابة الجودة

| الأمر | النتيجة | التفاصيل |
| --- | --- | --- |
| flutter pub get | نجح (exit 0) | 10 ثوانٍ، «Changed 5 dependencies!»، و78 حزمة لها إصدارات أحدث غير متوافقة مع القيود |
| flutter analyze | 33 ملاحظة، 0 أخطاء، 0 تحذيرات (exit 1) | 32 × deprecated_member_use و1 × use_build_context_synchronously، في 11.2 ثانية |
| flutter test | فشل (exit 1) | 16 ثانية، الاختبار الوحيد «Counter increments smoke test» في test/widget_test.dart يفشل |
| flutter build web | نجح (exit 0) | 96 ثانية، build/web = 73,680,338 بايت (70.3 ميجابايت)، main.dart.js = 3,828,807 بايت، canvaskit = 38,048,930 بايت |
| flutter build apk | لم يُشغَّل | لا يوجد Android SDK في البيئة، والبناء لا يُعتبر ناجحًا بدون SDK |

## أثر pub get على شجرة العمل

غيّر pub get أربعة ملفات مولَّدة ومقفلة، ولا شيء غيرها:

- pubspec.lock
- macos/Flutter/GeneratedPluginRegistrant.swift
- windows/flutter/generated_plugin_registrant.cc
- windows/flutter/generated_plugins.cmake

لا تغيير في lib ولا في android ولا في ios.

## ملاحظات من الفحص

- applicationId وnamespace هما com.alaksoftware.quranify2، وهذا يؤكد العيب الأول في برومت التنفيذ.
- assets/audio فيه خمسة ملفات: beach.mp3 (7,274,551 بايت)، birds.mp3 (927,893)، fire.mp3 (2,049,338)، rain.mp3 (6,324,950)، thunder.mp3 (740,544). المصدر غير موثّق في الريبو.
- lib/consts/sounds.dart فيه خمسة مداخل (empty, rain, beach, fire, birds) ولا يذكر thunder رغم وجود ملفه.
- لا يوجد مجلد docs في الريبو قبل هذه المرحلة.
- LICENSE: MIT، Copyright (c) 2025 Alperen Aksoy.

## ما لم يُنفَّذ في هذه المرحلة ولماذا

- أي تعديل على كود التطبيق أو على الاختبار الفاشل: ممنوع في المرحلة 0، والاختبار مكانه المرحلة 5.
- بناء APK: يحتاج Android SDK غير متاح في البيئة الحالية.

## تحديث البيئة بعد تسجيل الخط الأساس

بعد تسجيل الأرقام أعلاه، ثُبِّت Android SDK في البيئة: cmdline-tools، وplatform-tools، وplatforms;android-36، وbuild-tools;36.0.0، وتم قبول رخص SDK. صار `flutter doctor` يعرض Android toolchain ✓ على /downloads/sdk/android. الأرقام المسجَّلة أعلاه بقيت كما هي لأنها لحظة التشغيل، ولم يُعَد تشغيل أي أمر منها بعد تثبيت SDK.
