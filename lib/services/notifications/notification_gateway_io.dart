import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// تفاصيل إشعار الأذان: قناة الصوت المختار، أهمية عالية، وشاشة كاملة.
///
/// المسار الأساسي هو الإشعار نفسه: أهمية عالية + صوت الأذان + `CATEGORY_ALARM`
/// + `visibility public`، فبيظهر على شاشة القفل وبيشغّل الصوت **من غير** أي
/// إذن خاص. `fullScreenIntent: true` تحسين فوقه بس: لو إذن
/// `USE_FULL_SCREEN_INTENT` ممنوح بتطلع الشاشة، ولو مرفوض النظام بيتجاهل
/// الطلب بهدوء والإشعار بيفضل شغال — يعني الأذان ما بيتكسرش.
///
/// الخلفية: جوجل بتمنح الإذن ده تلقائيًا لتطبيقات الاتصال والمنبّه بس
/// (`docs/adhan-fsi-policy.md`)، فمينفعش أي وظيفة أساسية تعتمد عليه.
NotificationDetails adhanNotificationDetails(String? soundResource) =>
    NotificationDetails(
      android: AndroidNotificationDetails(
        // نفس القناة اللي `ensureAdhanChannel` بيضمنها لنفس الصوت.
        adhanChannelIdFor(soundResource),
        'تذكيرات ترتيل',
        channelDescription: 'تذكيرات ترتيل ومواقيت الصلاة',
        importance: Importance.high,
        priority: Priority.high,
        // مفيش صوت على الإشعار: الصوت ملك خدمة الأذان. لو القناة رنّت كمان
        // المستخدم بيسمع نغمة نظام بدل الأذان (مقاس على المحاكي ١٥ ديسمبر).
        playSound: false,
        sound: null,
        fullScreenIntent: true,
        category: AndroidNotificationCategory.alarm,
        ongoing: true,
        autoCancel: false,
        visibility: NotificationVisibility.public,
        // الأيقونة الصغيرة بس هي اللي بتتلوّن؛ سطح الإشعار من النظام.
        // ١٧ ديسمبر ٢٠٢٦: من غير `icon` صريح، البلجن بيرجع لـ
        // `context.getApplicationInfo().icon` = الأيقونة التكيفية، فالإشعار
        // بيطلع بشريحة مسطحة. أيقونة إشعار حقيقية بدلها.
        icon: kNotificationIconName,
        color: TarteelTokens.notificationIconTint,
        // زر إيقاف للـfallback: صوت القناة هو اللي بيصحّي المستخدم لما خدمة
        // الأذان ما تشتغلش، وإلغاء الإشعار بيوقف الصوت. أزرار الخدمة الحقيقية
        // (كتم/إيقاف/تقدّم) بتتعمل في الإشعار الأصلي جوه الخدمة نفسها.
        // المسار الكامل من الدرج: إيقاف الأذان، وفتح شاشة الأذان. «كتم»
        // بيتعمل في إشعار الخدمة نفسه لأنها هي اللي بتملك الصوت.
        actions: const <AndroidNotificationAction>[
          AndroidNotificationAction(
            'stop',
            'إيقاف الأذان',
            showsUserInterface: false,
            cancelNotification: true,
          ),
          AndroidNotificationAction(
            'open',
            'فتح',
            showsUserInterface: true,
          ),
        ],
      ),
      iOS: const DarwinNotificationDetails(),
    );

/// تنفيذ الإشعارات المحلية على أندرويد وiOS.
///
/// الموعد يُجدول بالتوقيت المحلي للجهاز (لا UTC) بتكرار يومي على نفس الساعة،
/// والوضع inexactAllowWhileIdle حتى لا نطلب إذن المنبّهات الدقيق.
class LocalNotificationGateway
    implements
        NotificationGateway,
        NotificationChannelCreator,
        NotificationPermissionProbe,
        NotificationShower,
        NotificationSchedulingErrors {
  LocalNotificationGateway({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  /// آخر نتيجة معروفة لإذن المنبّهات الدقيقة (أندرويد ١٢+).
  bool? _exactAllowed;

  static const String channelId = 'tarteel_reminder';

  /// قناة التذكيرات (الورد والمناسبات): معرّف جديد وأهمية عالية.
  ///
  /// معرّف جديد بقصد: أندرويد بيتجاهل تغيير أهمية قناة موجودة، فلو كنا
  /// غيّرنا أهمية `tarteel_reminder` نفسها كانت هتفضل `default` ونحسب إننا
  /// صلحنا. والقناة القديمة سايبينها في مكانها عشان ما نكسرش إشعارات مجدولة
  /// عليها.
  static const String reminderChannelId = 'reminder';

  /// قناة التنزيلات: أهمية عادية وبلا صوت، منفصلة عن التذكيرات والأذان.
  static const String downloadChannelId = 'downloads';
  static const String reminderChannelName = 'تذكيرات ترتيل';
  static const String reminderChannelDescription =
      'تذكيرات ترتيل ومواقيت الصلاة';

  final StreamController<Object> _schedulingErrors =
      StreamController<Object>.broadcast();

  @override
  Stream<Object> get schedulingErrors => _schedulingErrors.stream;

  static const String channelName = 'تذكيرات ترتيل';
  static const int reminderId = kReminderNotificationId;

  @override
  Future<void> initialize() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name.identifier));
    } catch (error) {
      // نفس معالجة المواقيت: مفيش سكوت على UTC، بنستخدم فرق الجهاز الفعلي.
      PrayerCalculator.useDeviceOffsetTimeZone();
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
    final error = await attemptSchedule(
      mode: mode,
      schedule: (scheduleMode) => _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: notificationDetails,
        androidScheduleMode: scheduleMode,
        matchDateTimeComponents: matchDateTimeComponents,
      ),
    );
    if (error == null) return;
    if (mode == AndroidScheduleMode.exactAllowWhileIdle) _exactAllowed = false;
    // بلع الخطأ كان بيخلّي فشل الجدولة غير مرئي. بنبعته للمستمعين.
    _schedulingErrors.add(error);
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
      notificationDetails: reminderNotificationDetails(
        description: 'تذكير يومي بورد القرآن',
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
      notificationDetails: reminderNotificationDetails(
        description: 'تذكيرات ترتيل اليومية',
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
      notificationDetails: adhanNotificationDetails(soundResource),
    );
  }

  /// قناة الأذان للصوت المختار — **قناة لكل صوت** (`adhan_makkah`…).
  ///
  /// عيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي): كان فيه قناة واحدة بمعرّف `adhan`،
  /// والصوت بيتغيّر بمسحها وإعادة إنشائها بنفس المعرّف. أندرويد بيحتفظ
  /// بإعدادات القناة، فالصوت فضل `tone_soft` بعد اختيار «أذان مكة»: الإشعار
  /// بيطلع والنغمة هي اللي بترن (١٫٢٥ ثانية مقابل دقيقة+ للأذان).
  ///
  /// عيب تاني (١٢ ديسمبر ٢٠٢٦، قياس على `a7070b7`): المسح كان معتمد على
  /// `getNotificationChannels()`، وهي رجّعت فاضي على أندرويد ١٤، فالقنوات
  /// فضلت بتتراكم (٤ قنوات بعد ٤ اختيارات). دلوقتي المسح بقايمة معروفة
  /// (`kKnownAdhanChannelIds`) مش بقايمة النظام، وكل مسح/إنشاء بيتسجل في
  /// اللوج عشان يتقاس من الجهاز.
  @override
  Future<void> ensureAdhanChannel(String? soundResource) async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;
    List<String> listed = const <String>[];
    try {
      final channels = await android.getNotificationChannels();
      listed = (channels ?? const <AndroidNotificationChannel>[])
          .map((channel) => channel.id)
          .toList();
    } catch (error) {
      developer.log('getNotificationChannels failed: $error',
          name: 'tarteel.notifications');
    }
    final plan = adhanChannelPlanFor(
      soundResource: soundResource,
      existingChannelIds: listed,
      knownChannelIds: kKnownAdhanChannelIds,
    );
    await applyAdhanChannelPlan(
      plan: plan,
      soundResource: soundResource,
      deleteChannel: (channelId) async {
        developer.log('delete adhan channel: $channelId',
            name: 'tarteel.notifications');
        await android.deleteNotificationChannel(channelId: channelId);
      },
      createChannel: (channelId, resource) async {
        developer.log('create adhan channel: $channelId -> $resource',
            name: 'tarteel.notifications');
        // القناة صامتة بقصد: **الخدمة** هي اللي بتشغّل الصوت بـUSAGE_ALARM.
        // عيب (١٥ ديسمبر ٢٠٢٦، قياس المحاكي): القناة كانت بتشغّل صوتها،
        // فالمستخدم سمع نغمة نظام (~٩ ثواني) بدل الأذان، والخدمة ما اشتغلتش.
        // صوت واحد بس: بتاع الخدمة.
        await android.createNotificationChannel(AndroidNotificationChannel(
          channelId,
          channelName,
          description: 'إشعار الأذان — الصوت من خدمة الأذان مش من القناة',
          importance: Importance.high,
          playSound: false,
          sound: null,
        ));
      },
    );
  }

  /// إشعار فوري على قناة التذكيرات (`reminder`).
  ///
  /// نفس قناة الورد والمناسبات (أهمية عالية + نغمة التطبيق الهادية) عشان
  /// المستخدم ما يلاقيش قناة زيادة في إعدادات أندرويد، والإشعار يبان بانر
  /// وميستقرّش في الدرج ساكت.
  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    await initialize();
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: downloadFinishedDetails(),
    );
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

/// تفاصيل إشعار التذكير: قناة `reminder` بأهمية عالية (بانر وصوت)، بدل
/// `default` اللي كانت بتستقر في الدرج من غير بانر.
NotificationDetails reminderNotificationDetails({String? description}) =>
    NotificationDetails(
      android: AndroidNotificationDetails(
        LocalNotificationGateway.reminderChannelId,
        LocalNotificationGateway.reminderChannelName,
        channelDescription:
            description ?? LocalNotificationGateway.reminderChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        // صوت التطبيق الهادي، مش صوت النظام: كل تطبيق بيطلع نفس النغمة
        // الافتراضية، والتذكير لازم يبقى مميز وهادي.
        sound: const RawResourceAndroidNotificationSound('tone_soft'),
        // ١٧ ديسمبر ٢٠٢٦: من غير `icon` صريح، البلجن بيرجع لـ
        // `context.getApplicationInfo().icon` = الأيقونة التكيفية، فالإشعار
        // بيطلع بشريحة مسطحة. أيقونة إشعار حقيقية بدلها.
        icon: kNotificationIconName,
        color: TarteelTokens.notificationIconTint,
      ),
      iOS: const DarwinNotificationDetails(),
    );

/// تفاصيل إشعار «خلص التنزيل»: قناة مستقلة، بلا صوت.
///
/// قبل كده كان بيستخدم قناة التذكيرات وصوتها، فإشعار تنزيل كان بيرن بنفس
/// نغمة تذكير الورد — والمستخدم ما كانش يقدر يقفل واحد منهم بس من إعدادات
/// أندرويد، لأنهم قناة واحدة.
NotificationDetails downloadFinishedDetails() => NotificationDetails(
      android: AndroidNotificationDetails(
        LocalNotificationGateway.downloadChannelId,
        'تنزيلات ترتيل',
        channelDescription: 'إشعار إن سورة خلصت تنزيلها',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        // التنزيل مش حدث عاجل: يظهر بلا صوت.
        playSound: false,
        enableVibration: false,
        // ١٧ ديسمبر ٢٠٢٦: من غير `icon` صريح، البلجن بيرجع لـ
        // `context.getApplicationInfo().icon` = الأيقونة التكيفية، فالإشعار
        // بيطلع بشريحة مسطحة. أيقونة إشعار حقيقية بدلها.
        icon: kNotificationIconName,
        color: TarteelTokens.notificationIconTint,
      ),
      iOS: const DarwinNotificationDetails(),
    );

/// يحاول الجدولة: بالوضع المطلوب، ولو فشل ينزل لغير دقيق.
///
/// بيرجّع الخطأ النهائي، أو `null` لو الجدولة نجحت بأي وضع. الفشل في الوضع
/// غير الدقيق معناه إن مفيش مسار أضيق، فبيترجع للمستدعي بدل ما يتبلع.
Future<Object?> attemptSchedule({
  required AndroidScheduleMode mode,
  required Future<void> Function(AndroidScheduleMode mode) schedule,
}) async {
  try {
    await schedule(mode);
    return null;
  } catch (error) {
    if (mode == AndroidScheduleMode.inexactAllowWhileIdle) return error;
    try {
      await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
      return null;
    } catch (fallbackError) {
      return fallbackError;
    }
  }
}

NotificationGateway createPlatformNotificationGateway() =>
    LocalNotificationGateway();
