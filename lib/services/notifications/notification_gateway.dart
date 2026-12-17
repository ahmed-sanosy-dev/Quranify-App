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
  /// يضمن وجود قناة أذان واحدة بالصوت المختار (قناة لكل صوت، والتانية تتشال).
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

/// بادئة معرّفات قنوات الأذان.
///
/// عيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي على test10): القناة كانت واحدة بمعرّف
/// `adhan`، والصوت كان بيتغيّر بمسحها وإعادة إنشائها بنفس المعرّف. أندرويد
/// بيحتفظ بإعدادات القناة، فالصوت فضل `tone_soft` بعد ما المستخدم اختار
/// «أذان مكة» — الإشعار بيطلع والنغمة هي اللي بترن.
///
/// الحل: **قناة لكل صوت**، ومعرّفها بيحمل اسم الصوت (`adhan_makkah`…). كل
/// قناة بتتعمل أول مرة بصوتها الصح، فما فيهاش «تحديث صوت» أصلًا، وفي نفس
/// الوقت قناة واحدة بس ظاهرة في إعدادات أندرويد لأن التانية بتتمسح.
const String kAdhanChannelIdPrefix = 'adhan_';

/// المعرّف القديم (قناة واحدة لكل الأصوات). بيتشال عند الترقية.
const String kLegacyAdhanChannelId = 'adhan';

/// معرّف قناة الأذان للصوت المختار.
///
/// `adhan_makkah` ← `adhan_makkah`، و`tone_soft` ← `adhan_soft`، فالمعرّف
/// نفسه بيقول الصوت، ومفيش مسار بيغيّر صوت قناة موجودة.
/// اسم أيقونة الإشعار الصغيرة (drawable). مصدر واحد للاسم، بيستخدمه
/// `audio_service` و`flutter_local_notifications` و`keep.xml` والبوابة.
///
/// ١٧ ديسمبر ٢٠٢٦: كان `ic_launcher_monochrome` — طبقة `<monochrome>` جوه
/// adaptive icon، مش أيقونة إشعار؛ بتطلع شريحة مسطحة في 24dp.
const String kNotificationIconName = 'ic_stat_tarteel';

String adhanChannelIdFor(String? soundResource) {
  if (soundResource == null || soundResource.isEmpty) {
    return '${kAdhanChannelIdPrefix}default';
  }
  final base = soundResource.startsWith(kAdhanChannelIdPrefix)
      ? soundResource.substring(kAdhanChannelIdPrefix.length)
      : soundResource;
  return '$kAdhanChannelIdPrefix$base';
}

/// معرّف تذكير الورد اليومي. ثابت واحد للجدولة والإلغاء، عشان إلغاء التذكير
/// ما يمسحش باقي الإشعارات (الأذان وتذكيرات المناسبات).
const int kReminderNotificationId = 3101;

/// خطة قناة الأذان: أنهي معرّف يتنشأ، وأنهي قنوات تتشال.
class AdhanChannelPlan {
  const AdhanChannelPlan({
    required this.channelId,
    required this.toDelete,
    required this.create,
  });

  /// معرّف القناة المطلوبة (بيحمل اسم الصوت).
  final String channelId;

  /// قنوات أذان قديمة تتشال: أي معرّف أذان تاني، والقناة القديمة `adhan`.
  final List<String> toDelete;

  /// ننشئ القناة؟ لأ لو موجودة — صوتها صح بحكم إن معرّفها هو الصوت.
  final bool create;
}

/// معرّفات كل قنوات الأذان اللي ممكن تكون موجودة على الجهاز (قناة لكل صوت).
///
/// لازمة لأن `getNotificationChannels()` **رجّعت فاضي** على أندرويد ١٤
/// (قياس ١٢ ديسمبر ٢٠٢٦ على `a7070b7`: ٤ قنوات أذان فضلوا موجودين بعد ٤
/// اختيارات). الاعتماد على قايمة النظام وحدها خلّى المسح ما يحصلش خالص.
///
/// `adhan_channel_per_sound_test` بيتأكد إن القايمة دي مطابقة لـ`PrayerSound`
/// كلها، فأي صوت جديد يضاف لازم يضاف هنا كمان وإلا الاختبار بيسقط.
const List<String> kKnownAdhanChannelIds = <String>[
  'adhan_makkah',
  'adhan_madinah',
  'adhan_classic',
  'adhan_fajr',
  'adhan_tone_soft',
  'adhan_tone_chime',
  'adhan_tone_alert',
];

/// خطة ضمان قناة الأذان للصوت المختار.
///
/// - [existingChannelIds]: اللي النظام رجّعه فعلًا (ممكن يبقى فاضي — عيب
///   أندرويد اللي فوق).
/// - [knownChannelIds]: المعرّفات اللي إحنا عارفين إن ممكن تكون موجودة.
///
/// أي معرّف أذان تاني (من الاتنين، ومن القناة القديمة `adhan`) بيتشال،
/// وقناة الصوت المختار بتتنشئ لو النظام ما قالش إنها موجودة. الهدف: قناة أذان
/// واحدة في إعدادات أندرويد — ومقيس باختبار `adhan_channel_per_sound_test`
/// (عدد القنوات بعد اختيار صوتين)، مش مفترض.
AdhanChannelPlan adhanChannelPlanFor({
  required String? soundResource,
  required List<String> existingChannelIds,
  List<String> knownChannelIds = const <String>[],
}) {
  final channelId = adhanChannelIdFor(soundResource);
  // لو النظام ما رجّعش أي قناة خالص، بنمشي على القايمة المعروفة (عيب
  // أندرويد ١٤). لو رجّع قايمة، بنحترمها وما بنمسحش قنوات مش موجودة.
  final effective = existingChannelIds.isEmpty
      ? <String>[...knownChannelIds, kLegacyAdhanChannelId]
      : existingChannelIds;
  final toDelete = effective
      .where((candidate) =>
          candidate != channelId &&
          (candidate == kLegacyAdhanChannelId ||
              candidate.startsWith(kAdhanChannelIdPrefix)))
      .toList();
  return AdhanChannelPlan(
    channelId: channelId,
    // الإنشاء بيعتمد على كلام النظام بس: لو ما قالش إن القناة موجودة بنطلب
    // إنشاءها (طلب إنشاء لقناة موجودة في أندرويد مش بيغيّر صوتها).
    toDelete: toDelete,
    create: !existingChannelIds.contains(channelId),
  );
}

/// ينفّذ الخطة على مخزن القنوات: يشيل القنوات التانية، وبعدين ينشئ المطلوبة.
///
/// التنفيذ هنا مش في الخطة، عشان الاختبار يقدر يشوف إن المسح بيتنادى فعلًا
/// (مش بس موجود في خطة) — وده اللي كان ناقص: الخطة كانت بتقول «امسح» والمسح
/// ما كانش بيوصل.
Future<void> applyAdhanChannelPlan({
  required AdhanChannelPlan plan,
  required String? soundResource,
  required Future<void> Function(String channelId) deleteChannel,
  required Future<void> Function(String channelId, String? soundResource)
      createChannel,
}) async {
  for (final channelId in plan.toDelete) {
    await deleteChannel(channelId);
  }
  if (plan.create) await createChannel(plan.channelId, soundResource);
}

/// ينشئ البوابة المناسبة للمنصة: تنفيذ حقيقي على أندرويد/iOS، ولا شيء على الويب.
NotificationGateway createNotificationGateway() =>
    platform.createPlatformNotificationGateway();
