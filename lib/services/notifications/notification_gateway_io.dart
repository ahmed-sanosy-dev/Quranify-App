import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// تنفيذ الإشعارات المحلية على أندرويد وiOS.
///
/// الموعد يُجدول بالتوقيت المحلي للجهاز (لا UTC) بتكرار يومي على نفس الساعة،
/// والوضع inexactAllowWhileIdle حتى لا نطلب إذن المنبّهات الدقيق.
class LocalNotificationGateway
    implements
        NotificationGateway,
        NotificationChannelCreator,
        NotificationPermissionProbe {
  LocalNotificationGateway({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  /// آخر نتيجة معروفة لإذن المنبّهات الدقيقة (أندرويد ١٢+).
  bool? _exactAllowed;

  static const String channelId = 'tarteel_reminder';

  static const String channelName = 'تذكيرات ترتيل';
  static const int reminderId = 3101;

  @override
  Future<void> initialize() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name.identifier));
    } catch (error) {
      // لو تعذّر اسم المنطقة، نكمل بتوقيت الجهاز الافتراضي بدل ما نفشل.
    }
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _plugin.initialize(settings: settings);
    _ready = true;
  }

  @override
  Future<bool> notificationsEnabled() async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return true;
    try {
      return await android.areNotificationsEnabled() ?? true;
    } catch (_) {
      // ما نقدرش نعرف ⇒ ما بنقولش للمستخدم إن إذنه مقفول.
      return true;
    }
  }

  @override
  Future<bool> requestPermission() async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      return granted ?? false;
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      final granted = await ios.requestPermissions(alert: true, sound: true);
      return granted ?? false;
    }
    return false;
  }

  @override
  Future<bool> canScheduleExact() async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    // غير أندرويد (iOS): الجدولة دقيقة بطبيعتها ومفيش إذن منبّهات منفصل.
    if (android == null) return true;
    try {
      final allowed = await android.canScheduleExactNotifications();
      _exactAllowed = allowed ?? true;
      return _exactAllowed!;
    } catch (error) {
      _exactAllowed = false;
      return false;
    }
  }

  @override
  Future<bool> requestExactAlarmsPermission() async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return true;
    try {
      final granted = await android.requestExactAlarmsPermission();
      _exactAllowed = granted ?? false;
      return _exactAllowed!;
    } catch (error) {
      _exactAllowed = false;
      return false;
    }
  }

  /// الوضع المناسب للجدولة الآن: دقيق لو الإذن متاح، وغير دقيق بدل ما نرمي.
  Future<AndroidScheduleMode> _scheduleMode() async => await canScheduleExact()
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  /// جدولة واحدة مع مسار احتياطي: لو أندرويد رفض الدقيق (الإذن اتسحب بين
  /// السؤال والجدولة) بنكمل غير دقيق بلا ما نرمي استثناء للمستخدم.
  Future<void> _zonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    DateTimeComponents? matchDateTimeComponents,
    required AndroidScheduleMode mode,
  }) async {
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: mode,
        matchDateTimeComponents: matchDateTimeComponents,
      );
    } catch (error) {
      if (mode == AndroidScheduleMode.inexactAllowWhileIdle) {
        // مفيش مسار أضيق من كده: بنسجّل ونكمل بدل ما نكسر الجدولة كلها.
        return;
      }
      _exactAllowed = false;
      try {
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: scheduledDate,
          notificationDetails: notificationDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: matchDateTimeComponents,
        );
      } catch (fallbackError) {}
    }
  }

  @override
  Future<void> scheduleDaily({
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    await initialize();
    await _plugin.cancel(id: reminderId);
    final now = tz.TZDateTime.now(tz.local);
    var next =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (!next.isAfter(now)) {
      next = tz.TZDateTime(
          tz.local, now.year, now.month, now.day + 1, hour, minute);
    }
    await _zonedSchedule(
      id: reminderId,
      title: title,
      body: body,
      scheduledDate: next,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: 'تذكير يومي بورد القرآن',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      mode: await _scheduleMode(),
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @override
  Future<void> scheduleWeekly({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    Set<int> weekdays = const <int>{},
  }) async {
    await initialize();
    await cancel(id);
    final now = tz.TZDateTime.now(tz.local);
    if (weekdays.isEmpty) {
      await _scheduleOne(
        id: id,
        now: now,
        hour: hour,
        minute: minute,
        title: title,
        body: body,
        weekday: null,
      );
      return;
    }
    for (final weekday in weekdays) {
      await _scheduleOne(
        id: id + weekday,
        now: now,
        hour: hour,
        minute: minute,
        title: title,
        body: body,
        weekday: weekday,
      );
    }
  }

  /// معرّف كل يوم = معرّف التذكير + رقم اليوم (١..٧)، فإلغاء التذكير يلغي أيامه كلها.
  Future<void> _scheduleOne({
    required int id,
    required tz.TZDateTime now,
    required int hour,
    required int minute,
    required String title,
    required String body,
    required int? weekday,
  }) async {
    var next =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (weekday == null) {
      if (!next.isAfter(now)) {
        next = tz.TZDateTime(
            tz.local, now.year, now.month, now.day + 1, hour, minute);
      }
    } else {
      while (next.weekday != weekday || !next.isAfter(now)) {
        next = tz.TZDateTime(
            tz.local, next.year, next.month, next.day + 1, hour, minute);
      }
    }
    await _zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: next,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: 'تذكيرات ترتيل اليومية',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      mode: await _scheduleMode(),
      matchDateTimeComponents: weekday == null
          ? DateTimeComponents.time
          : DateTimeComponents.dayOfWeekAndTime,
    );
  }

  @override
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {
    await initialize();
    await _plugin.cancel(id: id);
    if (!at.isAfter(DateTime.now())) return;
    await _zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      mode: await _scheduleMode(),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          kAdhanChannelId,
          channelName,
          channelDescription: 'تذكيرات ترتيل ومواقيت الصلاة',
          importance: Importance.high,
          priority: Priority.high,
          sound: soundResource == null
              ? null
              : RawResourceAndroidNotificationSound(soundResource),
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    );
  }

  /// قناة الأذان الوحيدة (`kAdhanChannelId`)، بصوت الأذان المختار.
  ///
  /// لو الصوت اتغيّر بنمسح القناة ونعيد إنشاءها بنفس المعرّف: أندرويد ما
  /// بيسمحش بتغيير صوت قناة موجودة، والمستخدم لازم يشوف قناة واحدة بس.
  @override
  Future<void> ensureAdhanChannel(String? soundResource) async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;
    final channels = await android.getNotificationChannels() ??
        <AndroidNotificationChannel>[];
    String? existingSound;
    for (final channel in channels) {
      if (channel.id != kAdhanChannelId) continue;
      final sound = channel.sound;
      existingSound =
          sound is RawResourceAndroidNotificationSound ? sound.sound : null;
    }
    final plan = adhanChannelPlan(
      existingSound: existingSound,
      desiredSound: soundResource,
    );
    for (final step in plan) {
      switch (step) {
        case AdhanChannelStep.delete:
          await android.deleteNotificationChannel(channelId: kAdhanChannelId);
        case AdhanChannelStep.create:
          await android.createNotificationChannel(AndroidNotificationChannel(
            kAdhanChannelId,
            channelName,
            description: 'تذكيرات ترتيل ومواقيت الصلاة',
            importance: Importance.high,
            sound: soundResource == null
                ? null
                : RawResourceAndroidNotificationSound(soundResource),
          ));
      }
    }
  }

  @override
  Future<void> cancel(int id) async {
    await initialize();
    for (var weekday = 0; weekday <= 7; weekday++) {
      await _plugin.cancel(id: id + weekday);
    }
  }

  @override
  Future<void> cancelAll() async {
    await initialize();
    await _plugin.cancel(id: reminderId);
  }
}

NotificationGateway createPlatformNotificationGateway() =>
    LocalNotificationGateway();
