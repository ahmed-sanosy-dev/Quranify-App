# خطة تقنية: شاشة الأذان الكاملة (Full-screen intent)

> خطة فقط — **مفيش تنفيذ**، والشكل بيتحدد من سبيت التصميم.

## الوضع الحالي (مقاس على `2580afe`)

- **مفيش** `USE_FULL_SCREEN_INTENT` في `android/app/src/main/AndroidManifest.xml`.
- **مفيش** `setFullScreenIntent` ولا `fullScreenIntent` في أي ملف Kotlin/Dart.
- **مفيش** أي Activity للأذان. الأذان دلوقتي صوت + إشعار فقط.
- الإشعارات بتتبني بـ`flutter_local_notifications 23.0.4`
  (`lib/services/notifications/notification_gateway_io.dart`)، وقنوات الأذان
  موجودة لكل صوت (`adhan_makkah` … `adhan_fajr`).

## اللي الحزمة بتوفره أصلًا (متحقَّق من كودها)

- `AndroidNotificationDetails(fullScreenIntent: true)` — موجود في 23.0.4
  (`notification_details.dart:153` و`method_channel_mappers.dart:283`).
- `requestFullScreenIntentPermission()` — بيفتح
  `Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT` وبيرجّع
  `NotificationManager.canUseFullScreenIntent()`
  (`FlutterLocalNotificationsPlugin.java:2127-2145`).
- حزمة البلجن نفسها **مش** بتعلن `USE_FULL_SCREEN_INTENT` في manifest-ها
  (فيه `VIBRATE` و`POST_NOTIFICATIONS` بس)، فلازم نتعلنه إحنا في manifest التطبيق.

يعني: **مش محتاجين كود Kotlin للإذن** — الإذن والتحويل لشاشة النظام جاهزين في
الحزمة. اللي محتاج بناء هو **شاشة الأذان نفسها** وربطها بالضغط على الإشعار.

## التصميم المقترح (يُعتمد بعد السبيت)

### ١) الشاشة
- صفحة Flutter (`AdhanScreen`) بتفتح من ضغطة الإشعار، مش Activity أصلية جديدة.
  السبب: نفس هوية التطبيق، وقابلة لـgolden tests، ومفيش نسخة UI تانية في Kotlin.
- محتواها (يتحدد شكله من السبيت): اسم الصلاة · الوقت · القارئ · زر إيقاف كبير.
- شاشة القفل: `setShowWhenLocked(true)` + `setTurnScreenOn(true)` على الـActivity
  المضيفة — بتتظبط من إعدادات `FlutterActivity` (`MainActivity`) أو من
  `MainActivity.onCreate` بسطرين، مش من Flutter.

### ٢) الإشعار اللي بيطلّع الشاشة
- نفس إشعار الأذان الحالي + `fullScreenIntent: true` + `category: alarm`
  + `ongoing: true` + `autoCancel: false`.
- القناة لازم تكون importance عالية (قنوات الأذان الحالية كذلك).
- **مهم:** لو الإذن مرفوض، `setFullScreenIntent` بيتبلع بهدوء والإشعار بيفضل
  شغال بالصوت — يعني الأذان ما بيتكسرش. ده السلوك اللي عايزينه.

### ٣) مسار الإذن جوه التطبيق
- في شاشة مواقيت الصلاة: صف «شاشة الأذان» بيقرا `canUseFullScreenIntent()`
  (عن طريق `requestFullScreenIntentPermission` مرة واحدة أو `canUseFullScreenIntent`
  لو الحزمة بتعرضه)، ولو مرفوض يبان زر «فعّل شاشة الأذان» + شرح عربي بسيط
  (ليه محتاجينه: تظهر شاشة الأذان وقت الأذان حتى والتليفون مقفول).
- الضغط بيفتح إعدادات النظام مباشرة. بعد الرجوع بنعيد القراءة ونحدّث الصف.
- **الأذان الصوتي مستقل تمامًا عن الحالة دي** — الإيقاف والجدولة ما بيتغيّروش.

### ٤) الإيقاف
- زر على الشاشة → نفس مسار «إيقاف الأذان» الموجود (خدمة الصوت).
- إجراء «إيقاف» في الإشعار نفسه (موجود/يتضاف).
- زرار الصوت: الشاشة بتستقبل `KEYCODE_VOLUME_DOWN/UP` وتوقّف الأذان وتقفل —
  يحتاج `AdhanScreen` تبقى قابلة لاستقبال المفاتيح (Flutter بيتعامل مع أزرار
  الصوت كمفاتيح نظام؛ الطريق المضمون: `onKeyDown` في `MainActivity` وقت ما
  الشاشة مفتوحة، وبيتبلّغ لـDart).

## قيود أندرويد ١٤ (API 34) — من التوثيق الرسمي

- `USE_FULL_SCREEN_INTENT` بقى افتراضيًا لتطبيقات الاتصال والمنبّه بس،
  وGoogle Play بيسحبه وقت التثبيت للتطبيقات اللي مش من النوعين.
- لازم نتحقق بـ`canUseFullScreenIntent()` قبل ما نعتمد على الشاشة.
- في Play Console فيه **إقرار إلزامي** لاستخدام الإذن (من ٣١ مايو ٢٠٢٤).
- الشاشة مش بتطلع لو قناة الإشعار importance واطي أو الإشعار مش مستخدم
  `setFullScreenIntent`.

## خطة القياس على المحاكي

1. `fsi_permission=granted` → الأذان في وقته → الشاشة تطلع لوحدها والتليفون مقفول.
2. `fsi_permission=denied` → نفس الأذان → **الصوت شغال** + الإشعار ظاهر،
   والشاشة ما تطلعش، والتطبيق ما بيتكسرش.
3. إيقاف من الشاشة · إيقاف من الإشعار · إيقاف بزر الصوت — التلاتة بيوقفوا الصوت.
4. لقطة للشاشة على ٣٩٠×٨٤٤ (ومعاها golden test في السويت).

## المخاطر

- **مراجعة Play:** الإقرار مطلوب؛ لو ما اتعملش ممكن الإذن يتسحب.
- **المصنّعين (OEM):** بعض الواجهات بتقتل التطبيقات في الخلفية؛ الشاشة ممكن
  تتأخر. الحل: الإشعار يفضل موجود، والاعتماد على الصوت مش على الشاشة.
- **شاشة القفل بأنماط معيّنة** (PIN): الشاشة بتطلع فوق القفل لكن مش بتفتح
  التليفون — ده سلوك مقصود.

## المصادر

- Full-screen intent limits (AOSP): https://source.android.com/docs/core/permissions/fsi-limits
- Behavior changes: Apps targeting Android 14: https://developer.android.com/about/versions/14/behavior-changes-14
- Play Console FSI requirements: https://support.google.com/googleplay/android-developer/answer/13392821

## تحديث ١٥ ديسمبر ٢٠٢٦ — الحالة واللي اتعمل

**اتعمل (مدفوع على `tarteel/phase-0-baseline`):**
- `USE_FULL_SCREEN_INTENT` معلن في المانيفست.
- `adhanNotificationDetails` في `notification_gateway_io.dart`: أهمية عالية +
  صوت الأذان + `CATEGORY_ALARM` + `ongoing` + `autoCancel: false` +
  `visibility public` + `fullScreenIntent: true`.
- `FullScreenIntentGate` + سطر «شاشة الأذان» في المواقيت بحالاته التلاتة.
- الـfallback بقى المسار الأساسي، ومكتوب بمصادره في `docs/adhan-fsi-policy.md`.
- قنوات منفصلة: `reminder` · `downloads` (بلا صوت) · `adhan_<sound>`.

**لسه مفتوح — `PendingIntent` لأزرار الأذان:**
الطريق العملي في Flutter هو `AndroidNotificationAction` مع
`showsUserInterface: false` + `onDidReceiveBackgroundNotificationResponse`
(المعالج بيشتغل في background isolate من غير ما التطبيق يفتح)، مش
`PendingIntent` خام لخدمة الصوت. القيد: المعالج لازم يوصل لخدمة الصوت
(`audio_service`) من isolate تاني، وده محتاج قرار معماري (بث أمر للخدمة عبر
`MethodChannel` ولا `AudioService` API). **محتاج جهاز للتحقق** لأن السلوك
بيظهر وقت إشعار حقيقي.

**و`MainActivity`:** `setShowWhenLocked(true)` + `setTurnScreenOn(true)` في
`onCreate` — سطرين Kotlin، بيتحقق منهم على جهاز.

## تصميم أزرار الأذان (قرار الأب، ١٥ ديسمبر ٢٠٢٦)

**المطلوب:** `AndroidNotificationAction` + `showsUserInterface: false`، والمعالج
يبعت أمر للخدمة، والخادم ما يعملش شغل تقيل، والأمر يبقى no-op آمن لو الخدمة
مش شغالة.

**عقدة تقنية لازم تتحل قبل التنفيذ:** معالج `onDidReceiveBackgroundNotificationResponse`
بيشتغل في **background isolate**، و`AudioHandler` بتاع `audio_service` عايش في
الـ**main isolate**. الـ`MethodChannel` من isolate تاني بيروح للمنصة مش للـ
main isolate، فالوصول للخدمة عبره محتاج طبقة Kotlin بتعيد البث لـDart —
طبقة زيادة بنفس النتيجة.

**البديل الأقرب لنفس القرار وبلا طبقة زيادة:** `IsolateNameServer`:
1. الـmain isolate بيسجّل `SendPort` باسم `tarteel/adhan_commands` وقت تشغيل
   الأذان.
2. المعالج في الـbackground isolate بيعمل `lookupPortByName` ويبعت
   `{'action': 'stop' | 'mute'}`.
3. لو البورت مش موجود (الخدمة مش شغالة) → **no-op** زي ما اتطلب بالظبط.
4. الـmain isolate بيستقبل ويستدعي إيقاف/كتم الأذان.

**سؤال للأب:** نمشي بـ`IsolateNameServer` (نفس السلوك، كود أقل، ونفس الضمان
إن الأمر ما يوصلش لنسخة حالة تانية) ولا نلتزم حرفيًا بـ`MethodChannel` +
طبقة Kotlin؟

## قرار ١٥ ديسمبر ٢٠٢٦ (الأب): تشغيل الأذان والتطبيق مقفول

**المسار المعتمد:** `AlarmManager` → `BroadcastReceiver` (Kotlin) → خدمة أمامية
بنوع `mediaPlayback` → تشغّل `AdhanPlayer` (just_audio بخصائص `USAGE_ALARM`)
وترفع إشعار ميديا حقيقي.

**التحقق من التوثيق:** «Your app invokes an exact alarm to complete an action
that the user requests» — من حالات الاستثناء المسموح بها لبدء خدمة أمامية من
الخلفية على أندرويد ١٢+.
المصدر: `developer.android.com/develop/background-work/services/fgs/restrictions-bg-start`.

**الموجود فعلًا في المانيفست (مقيس، مش مفترض):**
- `SCHEDULE_EXACT_ALARM` ✔ · `RECEIVE_BOOT_COMPLETED` ✔
- `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_MEDIA_PLAYBACK` ✔
- `com.ryanheise.audioservice.AudioService` معلنة بنوع `mediaPlayback` ✔
- مستقبِلات `flutter_local_notifications` (Scheduled + Boot) ✔
- **`USE_EXACT_ALARM` غير معلنة، ومش هتتضاف** (جوجل بتحصرها على المنبّه والساعة).
- الجدولة الحالية: `zonedSchedule` بـ`exactAllowWhileIdle` لو الإذن ممنوح، وإلا
  `inexactAllowWhileIdle` — يعني `AlarmManager` مستخدم بالفعل عن طريق البلجن.

**اللي محتاج بناء:**
1. `MethodChannel('tarteel/adhan_alarm')` في `MainActivity`: `schedule(id, atMillis)`
   و`cancel(id)` بتبني `PendingIntent` لـ`AdhanAlarmReceiver`.
2. `AdhanAlarmReceiver` (BroadcastReceiver): يبدأ `AdhanPlaybackService`
   بـ`startForegroundService`، ويحط العلم `tarteel_adhan=true` للـactivity لو
   المستخدم داس على الشاشة.
3. `AdhanPlaybackService` (ForegroundService بنوع `mediaPlayback`): يرفع إشعار
   الميديا ويشغّل الصوت، و**`stopSelf` لما الأذان يخلص** (مع `onFinished`).
4. `AdhanPlayer` يتوصّل بالخدمة بدل الـmain isolate لما التطبيق مقفول.

**جلسة الصوت:** جلسة منفصلة للأذان (قرار الأب) — متلمسش جلسة مشغّل القرآن.
