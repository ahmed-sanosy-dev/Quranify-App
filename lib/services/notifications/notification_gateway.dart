import 'notification_gateway_stub.dart'
    if (dart.library.io) 'notification_gateway_io.dart' as platform;

/// بوابة الإشعارات المحلية (FR-31).
///
/// الواجهة هنا نقية حتى تُختبَر السياسة بلا حزمة إشعارات، والتنفيذ الحقيقي في
/// `notification_gateway_io.dart` ولا يُستورد على الويب إطلاقًا.
abstract class NotificationGateway {
  Future<void> initialize();

  /// إذن المستخدم (أندرويد ١٣ وما بعده). ترجع true لو الإشعارات مسموحة.
  Future<bool> requestPermission();

  /// هل جدولة التنبيهات الدقيقة (بالثانية) متاحة الآن؟
  ///
  /// أندرويد ١٢+ بيسأل المستخدم إذن «المنبّهات والتذكيرات» (SCHEDULE_EXACT_ALARM)،
  /// ولو رفضه لازم نجدول تنبيهًا غير دقيق بدل ما نرمي استثناء.
  Future<bool> canScheduleExact();

  /// يطلب إذن المنبّهات الدقيقة، ويرجع true لو بقى متاحًا.
  Future<bool> requestExactAlarmsPermission();

  /// تذكير يومي في ساعة ودقيقة محددتين بالتوقيت المحلي للجهاز.
  Future<void> scheduleDaily({
    required int hour,
    required int minute,
    required String title,
    required String body,
  });

  /// تذكير متكرر في ساعة ودقيقة، مع أيام تكرار اختيارية (١ = الاثنين … ٧ = الأحد).
  ///
  /// مجموعة فاضية = كل يوم. التنفيذ الافتراضي يحوّل للتذكير اليومي حتى لا تنكسر
  /// البوابات القديمة، والتنفيذ الحقيقي يدعم الأيام.
  Future<void> scheduleWeekly({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    Set<int> weekdays = const <int>{},
  }) =>
      scheduleDaily(hour: hour, minute: minute, title: title, body: body);

  /// إشعار واحد في لحظة محددة، بصوت من ملفاتنا المولّدة (أذان الصلاة).
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {}

  /// يلغي تذكيرًا واحدًا بمعرّفه (ولا يمس غيره).
  Future<void> cancel(int id) async {}

  /// يلغي كل تذكير مجدول.
  Future<void> cancelAll();
}

/// قدرة إضافية: أخطاء الجدولة تظهر بدل ما تتبلع.
///
/// عيب (١٧ ديسمبر ٢٠٢٦): `_zonedSchedule` كانت بتبلع كل خطأ (واحد من مسارات
/// الـ`catch` كان فاضي)، فأي فشل في جدولة الأذان كان غير مرئي للمستخدم
/// وللمطوّر.
abstract class NotificationSchedulingErrors {
  Stream<Object> get schedulingErrors;
}

/// قدرة إضافية: هل الإشعارات مسموحة للمستخدم دلوقتي؟
///
/// عيب (١٧ ديسمبر ٢٠٢٦، أحمد): «التطبيق مبعتش إشعار صلاة ولا أي إشعار».
/// الإذن كان بيتطلب بس عند تفعيل أذان صلاة، ومفيش أي فحص عند فتح التطبيق،
/// فاللي إذنه مرفوض ما كانش يعرف إن كل الإشعارات صامتة.
abstract class NotificationPermissionProbe {
  Future<bool> notificationsEnabled();
}

/// قدرة إضافية: إنشاء قناة إشعار الأذان قبل أول جدولة.
///
/// عيب (١٢ ديسمبر ٢٠٢٦): أندرويد بيعمل القناة وقت **عرض** أول إشعار مش وقت
/// الجدولة (`FlutterLocalNotificationsPlugin.java:276-282` مقابل `:667-690`)،
/// فالمستخدم اللي بيفعّل «أذان الفجر» ويدوّر على صوت الأذان في إعدادات
/// أندرويد مش بيلاقي حاجة، ويحس إن الميزة مش شغالة.
///
/// واجهة منفصلة بدل ما نضيفها لـ`NotificationGateway` عشان البوابات القديمة
/// والاختبارات ما تتكسرش، والنداء بيحصل بـ`is` زي `PlaybackFailureSource`.
abstract class NotificationChannelCreator {
  /// يضمن وجود قناة الأذان الوحيدة بالصوت المختار.
  Future<void> ensureAdhanChannel(String? soundResource);
}

/// قدرة إضافية: إشعار فوري (مش مجدول).
///
/// كل الإشعارات في المشروع كانت مجدولة، فما كانش فيه مسار لعرض إشعار في
/// لحظته. «خلص تنزيل السورة» بيحصل دلوقتي، مش في وقت متفق عليه.
///
/// واجهة منفصلة عن [NotificationGateway] بنفس سبب [NotificationChannelCreator]:
/// البوابات الوهمية في الاختبارات ما تتكسرش لما نضيف قدرة جديدة.
abstract class NotificationShower {
  /// يعرض إشعارًا الآن، على قناة التذكيرات (`reminder`).
  Future<void> show({
    required int id,
    required String title,
    required String body,
  });
}

/// أساس معرّف إشعار «خلص التنزيل».
///
/// معرّف كل سورة = الأساس + رقمها، عشان تنزيل سورتين يعرض إشعارين، وإعادة
/// تنزيل نفس السورة تستبدل إشعارها بدل ما تكرره.
const int kDownloadNotificationBaseId = 3200;

/// معرّف قناة الأذان الوحيدة. كل أصوات الأذان على نفس القناة، عشان المستخدم
/// ما يلاقيش قناة لكل صوت في إعدادات أندرويد.
const String kAdhanChannelId = 'adhan';

/// معرّف تذكير الورد اليومي. ثابت واحد للجدولة والإلغاء، عشان إلغاء التذكير
/// ما يمسحش باقي الإشعارات (الأذان وتذكيرات المناسبات).
const int kReminderNotificationId = 3101;

/// خطوة في تحديث قناة الأذان.
enum AdhanChannelStep { delete, create }

/// خطة تحديث قناة الأذان لما الصوت يتغيّر.
///
/// أندرويد ما بيسمحش بتغيير صوت قناة موجودة، وفيه قناة واحدة بس: بنمسحها
/// ونعيد إنشاءها بنفس المعرّف بالصوت الجديد. لو الصوت هو نفسه مفيش أي خطوة،
/// عشان إعدادات المستخدم للقناة (أهمية/اهتزاز) ما ترجعش لقيمها الافتراضية
/// مع كل فتح للتطبيق.
List<AdhanChannelStep> adhanChannelPlan({
  required String? existingSound,
  required String? desiredSound,
}) {
  if (existingSound == desiredSound) return const <AdhanChannelStep>[];
  return const <AdhanChannelStep>[
    AdhanChannelStep.delete,
    AdhanChannelStep.create,
  ];
}

/// ينشئ البوابة المناسبة للمنصة: تنفيذ حقيقي على أندرويد/iOS، ولا شيء على الويب.
NotificationGateway createNotificationGateway() =>
    platform.createPlatformNotificationGateway();
