# سياسة `USE_FULL_SCREEN_INTENT` وقرار التصميم

> بحث بتاريخ ١٥ ديسمبر ٢٠٢٦، من مصادر جوجل الرسمية. الغرض: نعرف قبل ما نبني
> شاشة الأذان على إذن ممكن يترفض في المتجر.

## اللي بتقوله المصادر

**١) من ١٤ أندرويد الإذن بقى «special app access» مش إذن عادي**
(support.google.com/googleplay/android-developer/answer/13392821):
«For Android 14, `USE_FULL_SCREEN_INTENT` will switch from a normal permission
to a special apps access permission, and only apps whose core functionality is a
high-priority use case of setting an alarm or receiving phone or video calls
will be automatically granted».

**٢) المنح التلقائي مقصور على حالتين** (support.google.com/googleplay/android-developer/answer/9888170):
«Apps will only be automatically granted … if the core functionality of their
app falls under one of the below categories … Receiving phone or video calls ·
Setting an alarm». وأي تطبيق تاني «must request permission from the user».

**٣) إقرار إلزامي في Play Console**: «you are required to complete the Play
Console declaration starting May 31, 2024 … Starting January 22, 2025, for apps
targeting Android 14+, only apps that have calling or alarm functionalities will
have this permission enabled by default. Otherwise, you must get user permission
… and gracefully degrade the experience if denied» (نفس مصدر ١).

**٤) التطبيقات اللي بتطلب الإذن «subject to review»**، واللي مش مطابقة
«will not be automatically granted» (مصدر ٢).

**٥) سلوك النظام عند الرفض**: «the Google Play Store revokes the full-screen
intent (FSI) permission for apps that don't have calling or alarm
functionalities» (source.android.com/docs/core/permissions/fsi-limits)، والفحص
بـ`NotificationManager#canUseFullScreenIntent()`، والتفعيل اليدوي عن طريق
`ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT`.

## القرار

- **المسار الأساسي = إشعار عالي الأولوية** (`IMPORTANCE_HIGH` + صوت الأذان +
  `CATEGORY_ALARM` + `visibility public`) — بيظهر على شاشة القفل وبيشغّل الصوت
  **من غير** `USE_FULL_SCREEN_INTENT`.
- **الشاشة الكاملة تحسين اختياري فوقه**: `fullScreenIntent: true` على نفس
  الإشعار. لو الإذن ممنوح بتطلع الشاشة، ولو مرفوض النظام بيتجاهل الطلب بهدوء
  والإشعار بيفضل شغال بصوته.
- **مفيش أي مسار في التطبيق بيتوقف** على حالة الإذن ده: الجدولة والصوت
  والإيقاف كلهم مستقلين (متغطي بـ`prayer_full_screen_permission_test.dart`).
- **الطلب من جوه التطبيق** بس لما المستخدم يلمس سطر «شاشة الأذان»، مع شرح
  عربي للحالة والنتيجة.

## اللي لسه مفتوح

- هل تطبيق أذان يتقبل كـ«alarm app» في مراجعة Play؟ **مش مضمون**. الإقرار
  لازم يتكتب وقت النشر، والنتيجة مش معروفة قبل المراجعة.
- `POST_NOTIFICATIONS` (أندرويد ١٣+): لو المستخدم رفضه، الإشعارات كلها مش
  هتوصل. المسار الموجود: طلب عند أول فتح (`NotificationPermissionGate`)، بانر
  في الرئيسية (`notificationBannerText`)، وسنيك-بار عند تفعيل أول صلاة فيه
  «افتح الإعدادات» (`prayer_times_page.dart:185`). **الإذن ده أهم من الشاشة
  الكاملة**، لأنه بدونه مفيش أذان أصلًا.
