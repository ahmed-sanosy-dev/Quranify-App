# توقيع الإصدار — ترتيل

## الوضع الفعلي (10 ديسمبر 2026)

المفتاح موجود الآن، ومولَّد، ومرفوع إلى درايف أحمد. البناء يقرأ إعدادات
التوقيع من خارج الريبو ولا يحتوي أي كلمة سر.

| البند | القيمة |
| --- | --- |
| الملف | `tarteel-release.keystore` (PKCS12) |
| الاسم المستعار | `tarteel` |
| الخوارزمية | RSA 2048 |
| الصلاحية | 10000 يوم — من 10 ديسمبر 2026 إلى 27 أبريل 2054 |
| الحزمة | `com.tarteel.app` |
| بصمة الشهادة SHA-256 | `09:A6:B2:B6:EE:15:30:BF:63:9D:5D:36:0D:57:E9:86:B2:F1:4B:3F:67:92:AF:79:EA:4A:99:49:A3:00:C7:B9` |

مكان الحفظ: فولدر `tarteel-signing` في درايف أحمد
(`https://drive.google.com/drive/folders/1bZ6MQqJjDAQoO-a0s-3Wvlo-2LBgStjz`)، وفيه:

1. `tarteel-release.keystore` — المفتاح.
2. `tarteel-keystore-credentials.txt` — كلمة السر والـalias والبصمة.
3. `key.properties.txt` — مقطع جاهز يُنسخ إلى `key.properties` محليًا بعد تعديل مسار `storeFile`.

لم تُطبع كلمة السر في أي سجل ولا في أي رسالة، ولا توجد نسخة من المفتاح أو من
ملف كلمات السر داخل الريبو (تحقق بـ`git check-ignore`).

**لم يُوقَّع أي APK إصدار بعد**: بناء Android لا يكتمل في بيئة العمل الحالية
(Gradle daemon يُقتل لنقص الذاكرة)، وبناء الإصدار على GitHub Actions لم يُضف
بعد. أول APK موقّع فعليًا سيكون من GitHub Actions بعد إضافة المفتاح كـsecret.

## كيف يقرأ البناء المفتاح

`android/app/build.gradle.kts` يبحث بالترتيب:

1. متغير البيئة `TARTEEL_KEY_PROPERTIES` = مسار مطلق لملف `key.properties` خارج الريبو (المسار الموصى به).
2. `android/key.properties` داخل الريبو (مستثنى في `.gitignore`).
3. متغيرات بيئة منفصلة بلا أي ملف: `TARTEEL_STORE_FILE`، `TARTEEL_STORE_PASSWORD`، `TARTEEL_KEY_ALIAS`، `TARTEEL_KEY_PASSWORD` (اختياري، الافتراضي = كلمة سر المخزن).

المسار النسبي داخل `key.properties` يُفسَّر بالنسبة لمجلد الملف نفسه، فالفولدر
يمكن أن يكون في أي مكان.

### لو المفتاح غير موجود

البناء ينجح ويوقّع بمفتاح **debug**، ويطبع سطرًا صريحًا في اللوج:

```
[Tarteel] ⚠ تنبيه: لا يوجد مفتاح release ... هذا البناء موقَّع بمفتاح DEBUG وليس نسخة توزيع، ولا يصلح للنشر على Google Play.
```

ولمنع نشر نسخة موقّعة debug بالخطأ، عيّن `TARTEEL_REQUIRE_SIGNING=true`
(لـCI أو قبل النشر): البناء يفشل بخطأ صريح بدل التوقيع debug.

لا تُطبع كلمة السر في اللوج في أي حال؛ السطر يذكر مسار الملف والـalias فقط.

## ما تم التحقق منه بالأوامر (10 ديسمبر 2026)

| الحالة | النتيجة |
| --- | --- |
| لا مفتاح | `./gradlew :app:help` نجح، وطبع سطر تحذير debug |
| `TARTEEL_KEY_PROPERTIES` لملف خارج الريبو | نجح، وطبع مسار الملف و`alias=tarteel` |
| متغيرات بيئة منفصلة فقط | نجح، وطبع «متغيرات البيئة» و`alias=tarteel` |
| `TARTEEL_REQUIRE_SIGNING=true` بلا مفتاح | فشل بخطأ صريح كما هو مطلوب |
| `.gitignore` | `git check-ignore` يرفض `key.properties` و`*.keystore` و`*.jks` و`*.p12` |

بناء APK كامل (debug أو release) لا يعمل محليًا: Gradle daemon يُقتل لنقص
الذاكرة (`Gradle build daemon disappeared unexpectedly`). هذا سبب بقاء بناء
Android على GitHub Actions.

## الخطوات المتبقية (لأحمد أو للباني عند طلب صريح)

1. إضافة المفتاح إلى GitHub Actions كـsecret (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`) وتعديل الـworkflow ليبنى `--release` ويحمّل APK.
2. نسخة احتياطية من المفتاح في مكان ثانٍ غير درايف: فقد المفتاح يعني استحالة تحديث التطبيق على Google Play بنفس اسم الحزمة إلى الأبد.
3. قرار: كلمة السر بجوار المفتاح في نفس الفولدر تعني أن أي وصول للفولدر يمنح الاثنين. الأفضل نقل كلمة السر إلى مدير كلمات سر أحمد ويبقى المفتاح في الفولدر.
