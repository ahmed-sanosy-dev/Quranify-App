import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:quran_fi/components/drill_chevron.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/components/hijri_banner.dart';
import 'package:quran_fi/services/adhan_alarms.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/adhan_permission_notice.dart';
import 'package:quran_fi/services/adhan_toggle.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_location.dart';
import 'package:quran_fi/services/notifications/full_screen_intent.dart';
import 'package:quran_fi/services/power_protection.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/home_widget.dart';
import 'package:quran_fi/services/system_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// شاشة مواقيت الصلاة والأذان (م٢).
///
/// المواقيت تُحسب على الجهاز بلا إنترنت من إحداثيات المدينة وطريقة الحساب
/// والمذهب، وكل صلاة لها مفتاح تنبيه بصوت من نغمات التطبيق المولّدة.
class PrayerTimesPage extends StatefulWidget {
  const PrayerTimesPage({
    super.key,
    this.settings,
    this.scheduler,
    this.now,
    this.location,
    this.gateway,
    this.deviceZone,
    this.fullScreenGate,
    this.powerProtection,
  });

  final PrayerSettings? settings;
  final AdhanScheduler? scheduler;
  final DateTime? now;

  /// مصدر الموقع؛ الاختبارات بتحقن بديلًا بلا حزمة geolocator.
  final PrayerLocation? location;

  /// بوابة الإشعارات؛ الاختبارات بتحقن بديلًا بلا حزمة إشعارات.
  final NotificationGateway? gateway;

  /// منطقة توقيت الجهاز؛ الاختبارات بتحقنها بدل حزمة flutter_timezone.
  final String? deviceZone;

  /// إذن الشاشة الكاملة؛ الاختبارات بتحقن بديلًا بلا منصة.
  final FullScreenIntentGate? fullScreenGate;

  /// حماية الطاقة؛ الاختبارات بتحقن بديلًا بلا منصة.
  final PowerProtectionClient? powerProtection;

  @override
  State<PrayerTimesPage> createState() => _PrayerTimesPageState();
}

class _PrayerTimesPageState extends State<PrayerTimesPage>
    with WidgetsBindingObserver {
  late final PrayerSettings _settings =
      widget.settings ?? getIt<PrayerSettings>();
  late final AdhanScheduler? _scheduler = widget.scheduler ??
      (getIt.isRegistered<AdhanScheduler>() ? getIt<AdhanScheduler>() : null);
  late final PrayerLocation _location = widget.location ?? PrayerLocation();
  late final NotificationGateway? _gateway = widget.gateway ??
      (getIt.isRegistered<NotificationGateway>()
          ? getIt<NotificationGateway>()
          : null);
  bool _ready = false;

  /// فشل تجهيز الشاشة (قراءة الإعدادات، إذن المنبّهات، حماية البطارية،
  /// جدولة التنبيهات). قبل كده أي استثناء في أي واحدة منهم كان بيسيب
  /// `_ready` على false، فالشاشة تقعد على سبينر بيلف للأبد — المستخدم
  /// بيستنى وهو المفروض يعرف إن فيه حاجة غلط.
  bool _initFailed = false;

  /// حالة إذن «الشاشة الكاملة»: null يعني لسه ما سألناش النظام.
  bool? _fullScreenOk;

  /// حالة حماية الطاقة (استثناء البطارية + اسم الشركة).
  PowerProtectionState? _power;

  late final PowerProtectionClient _powerClient =
      widget.powerProtection ?? PowerProtectionClient();

  /// R3-٢: هل تنبيهات المنبّهات الدقيقة مسموحة؟ لو لأ، بنقول للمستخدم إن
  /// الأذان ممكن يتأخر دقايق بدل ما يفتكر إن التنبيه مظبوط بالثانية.
  bool _exactOk = true;

  /// R3-١: «موقعي» بيتكلم مع الجهاز، فبنقفل الصف وهو شغال.
  bool _locating = false;

  /// R3-٤: مؤقّت بيحرّك العدّاد التنازلي كل ثانية.
  Timer? _ticker;

  /// بثّ أخطاء الجدولة، لو البوابة بتوفّره.
  StreamSubscription<Object>? _scheduleErrors;
  String? _deviceZone;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
    // فشل الجدولة ما يفضلش صامتًا: المستخدم لازم يعرف إن الأذان مش هيتظبط.
    final gateway = _gateway;
    if (gateway is NotificationSchedulingErrors) {
      _scheduleErrors = (gateway as NotificationSchedulingErrors)
          .schedulingErrors
          .listen((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('تعذّر جدولة تنبيه الأذان. جرّب تقفل المفتاح وتفتحه تاني.'),
          duration: Duration(seconds: 8),
        ));
      });
    }
    if (widget.now == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
    _readDeviceZone();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _scheduleErrors?.cancel();
    super.dispose();
  }

  /// R3-٥: المواقيت محسوبة لمصر. لو توقيت الجهاز مختلف، بنقولها صريحة بدل
  /// ما نعرض وقت مش بتوقيت المستخدم.
  Future<void> _readDeviceZone() async {
    if (widget.deviceZone != null) {
      setState(() => _deviceZone = widget.deviceZone);
      return;
    }
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      if (mounted) setState(() => _deviceZone = zone.identifier);
    } catch (_) {
      // مفيش معلومات توقيت: مفيش تحذير.
    }
  }

  /// هل جهاز المستخدم في توقيت غير مصر؟ ساعتها المواقيت بتتعرض بتوقيت مصر
  /// (R3-١): الأرقام كانت بتتعرض بتوقيت الجهاز والجملة بتقول «بتوقيت مصر»،
  /// فالنص كان بيتناقض مع الأرقام.
  bool get _deviceOutsideEgypt {
    final zone = _deviceZone;
    if (zone == null) return false;
    return !zone.contains('Cairo');
  }

  /// نص وقت الصلاة بالشكل اللي بيتعرض للمستخدم.
  String _label(DateTime at) => _deviceOutsideEgypt
      ? PrayerCalculator.labelIn(at, zone: PrayerCalculator.egyptZone)
      : PrayerCalculator.label(at);

  /// الإذن ممكن يتغيّر والتطبيق مفتوح (المستخدم راح لإعدادات النظام ورجع).
  /// من غير الفحص ده الصفحة بتفضل على حالة قديمة: الكارت ما بيظهرش والمنبّهات
  /// القديمة بتفضل مسجّلة (مقاس ١٦ ديسمبر).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_recheckExactAlarms());
  }

  /// إذن المنبّهات الدقيقة من نفس المصدر اللي الـscheduler بيستخدمه
  /// (`AdhanAlarms`). لو الاتنين اختلفوا، الشاشة بتقول حاجة والجدولة بتعمل
  /// حاجة تانية — وده اللي حصل في قياس ١٦ ديسمبر.
  Future<bool> _exactAllowed() async {
    final alarms =
        getIt.isRegistered<AdhanAlarms>() ? getIt<AdhanAlarms>() : null;
    if (alarms != null) {
      try {
        return await alarms.canScheduleExact();
      } catch (_) {
        // منصة مش أندرويد: نرجع لبوابة الإشعارات.
      }
    }
    try {
      return await _gateway?.canScheduleExact() ?? true;
    } catch (error) {
      // قناة المنصة دي هي أكتر حاجة بتفشل على أجهزة الشركات. فشلها مش عيب
      // في الصفحة: بيتعامل زي الرفض، فيظهر سطر الإذن الموجود بدل ما الشاشة
      // كلها تقع.
      debugPrint('tarteel.adhan exact alarms check threw: $error');
      return false;
    }
  }

  Future<void> _recheckExactAlarms() async {
    final exact = await _exactAllowed();
    if (!mounted) return;
    final changed = exact != _exactOk;
    setState(() => _exactOk = exact);
    if (changed) await _sync(reason: 'تغيّر إذن المنبّهات الدقيقة');
  }

  Future<void> _init() async {
    if (_initFailed) setState(() => _initFailed = false);
    // كل خطوة في التجهيز محميّة على حدة: فشل واحدة مش معناه إن الشاشة
    // تفضل على السبينر، ومش معناه إن الباقي مايشتغلش.
    var failed = false;
    try {
      await _settings.load();
    } catch (error) {
      debugPrint('tarteel.prayer init failed at load: $error');
      failed = true;
    }
    // حالة الخطأ بتظهر فورًا: الخطوات اللي بعدها (إذن المنبّهات، حماية
    // البطارية، الجدولة) مش هتمنع المستخدم من إنه يعرف إن فيه مشكلة —
    // وواحدة منهم ممكن تعلّق، والانتظار مش رسالة.
    if (failed && mounted) setState(() => _initFailed = true);
    final exact = await _exactAllowed();
    // سطر في الـlogcat يقول القيمة اللي اتقاس عليها القرار. `debugPrint` مش
    // `developer.log`: التانية مش بتوصل logcat في الـrelease، وده اللي خلّى
    // السطر ما يظهرش في قياس ١٦ ديسمبر.
    debugPrint('tarteel.adhan exact alarms allowed=$exact');
    if (mounted) {
      setState(() {
        _exactOk = exact;
        _ready = true;
      });
    }
    try {
      await _loadPowerState();
    } catch (error) {
      debugPrint('tarteel.prayer init failed at power state: $error');
      failed = true;
    }
    // R3-٢ (١١ ديسمبر ٢٠٢٦): الجدولة كانت بتتحدّث بس من _toggle و_pickFromList
    // وأزرار الصوت، فلو الأذان مضبوط من قبل وفتح المستخدم التطبيق بعد يومين
    // مفيش حاجة بتعيد جدولة الأيام الجديدة — التنبيهات بتخلص وتموت. بنعيد
    // الجدولة عند كل فتح، وبنسجّل سطر في الكونسول يثبت إن ده بيحصل.
    try {
      await _sync(reason: 'فتح الشاشة');
    } catch (error) {
      debugPrint('tarteel.prayer init failed at sync: $error');
      failed = true;
    }
    if (mounted) setState(() => _initFailed = failed);
  }

  /// R3-٢: طلب إذن المنبّهات الدقيقة ثم إعادة الجدولة على المسار الدقيق.
  Future<void> _askExactAlarms() async {
    final granted = await _gateway?.requestExactAlarmsPermission() ?? false;
    if (!mounted) return;
    setState(() => _exactOk = granted);
    if (granted) await _sync();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(granted
          ? 'تم · تنبيه الأذان بقى في وقته بالثانية'
          : 'لسه مرفوض. الأذان مش هيرنّ في وقته لحد ما تسمح بيه.'),
    ));
  }

  Future<void> _sync({String reason = 'تغيير إعداد'}) async {
    // ودجت المواقيت بياخد نفس البيانات بعد أي تغيير في الإعدادات (مدينة،
    // طريقة حساب، مذهب)، فالودجت ما يفضلش على مواقيت قديمة.
    await publishWidgetPrayer(settings: _settings, now: _now);
    final scheduler = _scheduler;
    if (scheduler == null) return;
    await scheduler.sync(now: _now);
    if (mounted) setState(() {});
  }

  Future<void> _toggle(PrayerName name, bool value) async {
    // R3-٣: أول ما المستخدم يفعّل أذان، لازم نطلب إذن الإشعارات. قبل كده
    // كان بيتفعّل والإشعارات مرفوضة، فما بيوصلهوش حاجة وهو فاكر إنه مفعّل.
    if (value) {
      final granted = await _gateway?.requestPermission() ?? true;
      if (!granted && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('من غير إذن الإشعارات الأذان مش هيوصلك'),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: 'افتح الإعدادات',
            onPressed: () => const SystemSettings().openNotificationSettings(),
          ),
        ));
      }
    }
    // ١٧ ديسمبر ٢٠٢٦: التسلسل (حفظ + reset للتنبيه المسموح مرة واحدة + تحديث
    // الودجت + مزامنة الجدولة) بقى في `applyAdhanToggle` لأن المفتاح ده بقى
    // موجود في الإعدادات كمان — مسار واحد للاتنين.
    await applyAdhanToggle(
      settings: _settings,
      name: name,
      value: value,
      scheduler: _scheduler,
      gateway: _gateway,
      now: _now,
    );
    if (mounted) setState(() {});
  }

  /// R3-١: «موقعي» — إذن الموقع، الإحداثيات، وأقرب مدينة من القايمة.
  Future<void> _useMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    PrayerLocationResult result;
    try {
      result = await _location.locate();
    } finally {
      if (mounted) setState(() => _locating = false);
    }
    if (!mounted) return;
    if (result.hasFix) {
      await _settings.setLocation(
        result.latitude!,
        result.longitude!,
        fromDevice: true,
        accuracyMeters: result.accuracyMeters,
      );
      await _sync();
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.messageAr)));
      return;
    }
    // مسار الرفض: رسالة واضحة، والقايمة اليدوية تحت زي ما هي.
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(result.messageAr),
      duration: const Duration(seconds: 8),
      action: result.status == PrayerLocationStatus.deniedForever
          ? SnackBarAction(
              label: 'افتح الإعدادات',
              onPressed: () => _location.openAppSettings(),
            )
          : null,
    ));
  }

  /// ملخّص حالة حماية الأذان في سطر واحد — بلا وعود.
  String get _adhanProtectionSummary {
    final batteryOk = _power?.ignoringBatteryOptimizations;
    if (_fullScreenOk == true && batteryOk == true) return 'مفعّلة';
    // حالة مش معروفة: بنقول «افحص» مش «مقفول» — ما ندّعيش معرفة مش عندنا.
    if (_fullScreenOk == null && batteryOk == null) return 'اضغط للفحص';
    return 'محتاجة تفعيل — اضغط';
  }

  Future<void> _loadPowerState() async {
    try {
      final state = await _powerClient.state();
      if (!mounted) return;
      setState(() => _power = state);
    } catch (_) {
      // ما نقدرش نقرا الحالة ⇒ ما بنقولش للمستخدم إنها مقفولة.
    }
  }

  /// شيت حماية الأذان: كل بند بحالته الظاهرة، والناقص فوق.
  ///
  /// الشيت كان تلات بنود بنفس الشكل، فالمستخدم ما كانش يعرف إيه الناقص.
  /// دلوقتي: شارة حالة جنب كل بند (✓ مفعّلة · محتاجة تفعيل · اضغط للفحص)،
  /// والترتيب بيبدأ بالناقص، ولو كله تمام بيقول «الأذان محمي» في سطر واحد.
  Future<void> _showAdhanProtectionSheet() async {
    final colors = Theme.of(context).colorScheme;
    final battery = _power?.ignoringBatteryOptimizations;
    final fsi = _fullScreenOk;

    final items = <_ProtectionItem>[
      _ProtectionItem(
        title: 'شاشة الأذان الكاملة',
        state: fsi == null
            ? _ProtectionState.unknown
            : (fsi ? _ProtectionState.done : _ProtectionState.needed),
        note: fsi == true
            ? 'بتظهر وقت الأذان حتى والتليفون مقفول.'
            : 'لو مقفولة، الأذان شغال بالصوت والإشعار بس.',
        onTap: () {
          Navigator.of(context).pop();
          _askFullScreen();
        },
      ),
      _ProtectionItem(
        title: 'الأذان في الخلفية',
        state: battery == null
            ? _ProtectionState.unknown
            : (battery ? _ProtectionState.done : _ProtectionState.needed),
        note: battery == false
            ? 'الأذان ممكن يتقطع — اضغط للتفعيل.'
            : 'بعض أجهزة أندرويد بتقتل التطبيق في الخلفية فتقطع التنبيه.',
        onTap: () async {
          Navigator.of(context).pop();
          await _powerClient.requestBatteryExemption();
          await _loadPowerState();
        },
      ),
      _ProtectionItem(
        title: 'التشغيل التلقائي',
        // إعداد نظام ما بنقدرش نقراه: بنقول الحقيقة إنه محتاج فحص يدوي.
        state: _ProtectionState.unknown,
        note: autostartLabel(_power?.manufacturer ?? ''),
        onTap: () async {
          Navigator.of(context).pop();
          await _powerClient.openAutostart();
        },
      ),
    ];

    final sorted = <_ProtectionItem>[
      ...items.where((i) => i.state == _ProtectionState.needed),
      ...items.where((i) => i.state == _ProtectionState.unknown),
      ...items.where((i) => i.state == _ProtectionState.done),
    ];
    final allDone = items.every((i) => i.state == _ProtectionState.done);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TarteelTokens.spaceMd,
                TarteelTokens.spaceMd,
                TarteelTokens.spaceMd,
                TarteelTokens.spaceXs,
              ),
              child: Text(
                allDone ? 'الأذان محمي' : 'حماية الأذان',
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
            ),
            if (!allDone)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  TarteelTokens.spaceMd,
                  0,
                  TarteelTokens.spaceMd,
                  TarteelTokens.spaceSm,
                ),
                child: Text(
                  'البند الناقص فوق، وكل بند بيقول حالته.',
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 12,
                    color: colors.outline,
                  ),
                ),
              ),
            for (final item in sorted)
              ListTile(
                title: Text(
                  item.title,
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    color: colors.onSurface,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    item.note,
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 12,
                      height: 1.4,
                      color: colors.outline,
                    ),
                  ),
                ),
                trailing: _ProtectionBadge(state: item.state),
                onTap: item.onTap,
              ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  /// يفتح إعدادات النظام لتفعيل الشاشة الكاملة، ويحدّث السطر بالنتيجة.
  ///
  /// الأذان الصوتي مستقل تمامًا عن الحالة دي: الرفض ما بيوقفش الصوت ولا
  /// بيأثر على الجدولة.
  Future<void> _askFullScreen() async {
    final gate = widget.fullScreenGate ?? const LocalFullScreenIntentGate();
    final granted = await gate.request();
    if (!mounted) return;
    setState(() => _fullScreenOk = granted);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(granted
          ? 'شاشة الأذان اتفعّلت'
          : 'الشاشة لسه مقفولة — الأذان هيفضل شغال بالصوت'),
      duration: const Duration(seconds: 3),
    ));
  }

  /// وصف الوضع الحالي للموقع في سطر واحد: اسم المكان + **مين اختاره**.
  ///
  /// تلات حالات، مش اتنين: الجهاز، أو التطبيق (افتراضي)، أو المستخدم.
  /// قبل كده الافتراضي كان بيتكتب «يدوي»، فمستخدم رفض إذن الموقع كان بيقرا
  /// «رشيد · يدوي» ويحسب إنه هو اللي اختار رشيد — ومواقيته بتتحسب على
  /// مدينة ما اختارهاش.
  String get _locationValue {
    if (_settings.usesLocation) {
      return 'موقع الجهاز · ${_settings.coordinates.placeLabel}';
    }
    if (_settings.cityWasChosen) {
      return '${_settings.city.nameAr} · يدوي';
    }
    return '${_settings.city.nameAr} · افتراضي';
  }

  /// الأفعال المتاحة للموقع: موقع الجهاز، أو مدينة من القايمة، أو إحداثيات.
  Future<void> _showLocationActions() async {
    final colors = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      isScrollControlled: true,
      builder: (sheetContext) {
        void run(VoidCallback action) {
          Navigator.of(sheetContext).pop();
          action();
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(TarteelTokens.spaceMd),
                child: Text(
                  'تغيير الموقع',
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.primary,
                  ),
                ),
              ),
              ListTile(
                leading: Icon(Icons.my_location, color: colors.primary),
                title: const Text('استخدم موقع الجهاز'),
                subtitle: const Text('أدق مواقيت، ومحتاج إذن الموقع'),
                onTap: () => run(_useMyLocation),
              ),
              ListTile(
                leading: Icon(Icons.location_city, color: colors.primary),
                title: const Text('اختر مدينة من القايمة'),
                onTap: () => run(_pickCity),
              ),
              ListTile(
                leading: Icon(Icons.edit_location_alt, color: colors.primary),
                title: const Text('إدخال إحداثيات يدويًا'),
                onTap: () => run(_enterCoordinates),
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  /// إدخال الإحداثيات يدويًا لمن مش عايز يدي إذن الموقع.
  Future<void> _enterCoordinates() async {
    final latitudeController = TextEditingController(
        text: _settings.latitude?.toStringAsFixed(4) ?? '');
    final longitudeController = TextEditingController(
        text: _settings.longitude?.toStringAsFixed(4) ?? '');
    final formKey = GlobalKey<FormState>();

    String? validateLatitude(String? value) {
      final parsed = double.tryParse((value ?? '').replaceAll(',', '.').trim());
      if (parsed == null) return 'اكتب رقم لخط العرض';
      if (parsed < -90 || parsed > 90) return 'خط العرض من -٩٠ إلى ٩٠';
      return null;
    }

    String? validateLongitude(String? value) {
      final parsed = double.tryParse((value ?? '').replaceAll(',', '.').trim());
      if (parsed == null) return 'اكتب رقم لخط الطول';
      if (parsed < -180 || parsed > 180) return 'خط الطول من -١٨٠ إلى ١٨٠';
      return null;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إدخال إحداثيات'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: latitudeController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'خط العرض (مثال: 31.4044)',
                ),
                validator: validateLatitude,
              ),
              const SizedBox(height: TarteelTokens.spaceSm),
              TextFormField(
                controller: longitudeController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'خط الطول (مثال: 30.4164)',
                ),
                validator: validateLongitude,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );

    final latitude =
        double.tryParse(latitudeController.text.replaceAll(',', '.').trim());
    final longitude =
        double.tryParse(longitudeController.text.replaceAll(',', '.').trim());
    if (confirmed != true || latitude == null || longitude == null) return;
    await _settings.setLocation(latitude, longitude);
    await _sync();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('المواقيت بقت على الإحداثيات اللي كتبتها · '
          '${_settings.coordinates.coordinatesLabel}'),
    ));
  }

  /// قايمة المدن، وأولها «موقعي» وبعدها الإدخال اليدوي.
  Future<void> _pickCity() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('المدينة'),
        children: [
          SimpleDialogOption(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _useMyLocation();
            },
            child: Row(
              children: [
                Icon(Icons.my_location,
                    color: Theme.of(dialogContext).colorScheme.primary),
                const SizedBox(width: TarteelTokens.spaceSm),
                const Expanded(child: Text('موقعي')),
              ],
            ),
          ),
          SimpleDialogOption(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              _enterCoordinates();
            },
            child: Row(
              children: [
                Icon(Icons.edit_location_alt_outlined,
                    color: Theme.of(dialogContext).colorScheme.outline),
                const SizedBox(width: TarteelTokens.spaceSm),
                const Expanded(child: Text('إدخال إحداثيات يدويًا')),
              ],
            ),
          ),
          const Divider(height: TarteelTokens.spaceMd),
          for (final city in PrayerCity.presets)
            SimpleDialogOption(
              onPressed: () async {
                await _settings.clearLocation();
                await _settings.setCity(city);
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              },
              child: Row(
                children: [
                  Expanded(child: Text(city.nameAr)),
                  if (!_settings.usesLocation && city == _settings.city)
                    Icon(Icons.check,
                        color: Theme.of(dialogContext).colorScheme.primary),
                ],
              ),
            ),
        ],
      ),
    );
    await _sync();
    if (mounted) setState(() {});
  }

  Future<void> _pickFromList<T>({
    required String title,
    required List<T> values,
    required String Function(T) label,
    required T selected,
    required Future<void> Function(T) onPick,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(title),
        children: [
          for (final value in values)
            SimpleDialogOption(
              onPressed: () async {
                await onPick(value);
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              },
              child: Row(
                children: [
                  Expanded(child: Text(label(value))),
                  if (value == selected)
                    Icon(Icons.check,
                        color: Theme.of(dialogContext).colorScheme.primary),
                ],
              ),
            ),
        ],
      ),
    );
    await _sync();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final times = _settings.today(_now);
    final next = _settings.nextPrayer(_now);
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('مواقيت الصلاة')),
      body: _initFailed
          ? _PrayerInitError(onRetry: _init)
          : !_ready
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                    TarteelTokens.spaceLg,
                    TarteelTokens.spaceMd,
                    TarteelTokens.spaceLg,
                    // مساحة الشريط العائم: آخر كارت («آخر مواقيت محفوظة») كان
                    // بيتقطع تحته.
                    TarteelTokens.navScrimHeight,
                  ),
                  children: [
                    // التاريخ الهجري (طلب أحمد، ١٠ ديسمبر ٢٠٢٦).
                    HijriBanner(date: _now),
                    const SizedBox(height: TarteelTokens.spaceSm),
                    if (next != null)
                      Container(
                        padding: const EdgeInsets.all(TarteelTokens.spaceMd),
                        decoration: BoxDecoration(
                          // الثيم الورقي الفاتح بيشيل تمييز أفتح من الغوامق،
                          // فشدّة التمييز والحد بتزيد عليه بس (أرقام المصمم في
                          // مراجعة الرندرات، ١٥ ديسمبر ٢٠٢٦: ٠٫١٤/٠٫٣٠ غامق،
                          // ٠٫١٨/٠٫٣٨ فاتح).
                          color: Color.alphaBlend(
                            colors.primary.withValues(
                              alpha: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? 0.14
                                  : 0.18,
                            ),
                            colors.surface,
                          ),
                          borderRadius:
                              BorderRadius.circular(TarteelTokens.radiusMd),
                          border: Border.all(
                            color: colors.primary.withValues(
                              alpha: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? 0.30
                                  : 0.38,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'الصلاة الجاية: ${next.name.arabic}',
                              style: TextStyle(
                                fontFamily: TarteelTokens.headingFontFamily,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: colors.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_label(next.at)} · ${_settings.effectiveCity.nameAr}',
                              style: TextStyle(
                                fontFamily: TarteelTokens.bodyFontFamily,
                                fontSize: 13,
                                color: colors.outline,
                              ),
                            ),
                            const SizedBox(height: 2),
                            // R3-٤: العدّاد التنازلي للصلاة الجاية.
                            //
                            // ١٦ ديسمبر ٢٠٢٦: النص جوّه قرص مصبوغ بلون التمييز
                            // نفسه، فـ`primary` على خلفية `primary` مش تباين.
                            // على ورق المصحف كانت ٤٫٣٢ والمطلوب ٤٫٥. القاعدة:
                            // نص فوق غسيل التمييز = `accentDeep` (أغمق درجة
                            // في نفس العائلة)، وبيفضل صح على الثيمات الغامقة
                            // لأن `accentDeepColor` بترجع `accent` لو مش معرّف.
                            Text(
                              'باقي ${countdownLabel(next.at.difference(_now))}',
                              style: TextStyle(
                                fontFamily: TarteelTokens.bodyFontFamily,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                // القاعدة (١٦ ديسمبر ٢٠٢٦): **النص بيتلوّن
                                // بدور من وظيفته، وعمره ما بيتلوّن بلون
                                // الخلفية.**
                                //
                                // القرص ده **غسيل** تمييز (١٤–١٨٪ فوق السطح)
                                // مش تمييز مصمت، فهو سطح عادي ملوّن قليلًا →
                                // دوره `text.primary`. جرّبت `on.accent`
                                // الأول: ١٫٢٦ على نيلي وعبّاسي وليلة المحراب،
                                // و١٫٥٠ على ورق المصحف — لأنه معرّف للنص فوق
                                // **تمييز مصمت** مش فوق غسيل.
                                color: colors.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    // لو توقيت الجهاز مش توقيت مصر، المواقيت المعروضة محسوبة
                    // بتوقيت القاهرة. السطر بيقول الحقيقة في جملة واحدة بدل ما
                    // يشرح للمستخدم ليه جهازه مختلف (مراجعة ١٥ ديسمبر ٢٠٢٦).
                    if (_deviceZone != null && !_deviceZone!.contains('Cairo'))
                      Padding(
                        padding:
                            const EdgeInsets.only(top: TarteelTokens.spaceSm),
                        child: Text(
                          'المواقيت بتوقيت القاهرة.',
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 12,
                            height: 1.5,
                            color: colors.outline,
                          ),
                        ),
                      ),
                    if (!_exactOk)
                      Container(
                        margin:
                            const EdgeInsets.only(top: TarteelTokens.spaceSm),
                        padding: const EdgeInsets.all(TarteelTokens.spaceSm),
                        decoration: BoxDecoration(
                          // قرار ٢٠ ديسمبر ٢٠٢٦: الأذان شغال بمؤقت غير دقيق،
                          // فالحالة مش خطأ. خلفية محايدة بلون الأكسنت بدل
                          // لون `error` الأحمر اللي كان بيقول للمستخدم إن
                          // التطبيق واقع.
                          color: Color.alphaBlend(
                            colors.primary.withValues(alpha: 0.08),
                            colors.surface,
                          ),
                          borderRadius:
                              BorderRadius.circular(TarteelTokens.radiusMd),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              // ٢٠ ديسمبر ٢٠٢٦: سطر واحد من نفس المصدر اللي
                              // بيستخدمه كارت الرئيسية — الحقيقة بهدوء.
                              AdhanPermissionNotice.line,
                              style: TextStyle(
                                fontFamily: TarteelTokens.bodyFontFamily,
                                fontSize: 12,
                                height: 1.5,
                                color: colors.onSurface,
                              ),
                            ),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton(
                                onPressed: _askExactAlarms,
                                child: const Text('اسمح بالمنبّهات الدقيقة'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: TarteelTokens.spaceMd),
                    // §٢٢ «حالات صف الصلاة — ثلاث، لا اثنتان»: المنقضي
                    // `text.muted`، القادم `accent` مع لافتة «القادمة»،
                    // والباقي `text.primary`. **المنقضي بلا أي علامة** —
                    // التطبيق ما بيعرفش هل المستخدم صلّى.
                    for (final name in PrayerName.values) ...[
                      _prayerRow(name, times[name]!),
                      // §٢٢: الشروق صف كامل بين الفجر والظهر — مش صلاة، ومالوش
                      // أذان ولا مفتاح، ولونه `--sub` لأنه فرق بنيوي.
                      if (name == PrayerName.fajr)
                        _sunriseRow(_settings.sunriseFor(_now)),
                    ],
                    const Divider(height: TarteelTokens.spaceLg),
                    // صف واحد للموقع بدل تلاتة (١٥ ديسمبر ٢٠٢٦): «موقعي» و«تحديد
                    // الموقع يدويًا» و«المدينة» كانوا بيقولوا نفس الحاجة بثلاث
                    // صيغ. دلوقتي سطر واحد بيقول الوضع الحالي، والدوس بيفتح
                    // الأفعال المتاحة.
                    _SettingRow(
                      label: 'الموقع',
                      icon: Icons.place_outlined,
                      value: _locationValue,
                      onTap: () {
                        if (!_locating) _showLocationActions();
                      },
                    ),
                    _SettingRow(
                      label: 'طريقة الحساب',
                      icon: Icons.calculate_outlined,
                      value: _settings.method.arabic,
                      onTap: () => _pickFromList<PrayerMethod>(
                        title: 'طريقة الحساب',
                        values: PrayerMethod.values,
                        label: (method) => method.arabic,
                        selected: _settings.method,
                        onPick: _settings.setMethod,
                      ),
                    ),
                    _SettingRow(
                      label: 'وقت العصر',
                      icon: Icons.wb_twilight,
                      value: _settings.madhab.arabic,
                      onTap: () => _pickFromList<AsrMadhab>(
                        title: 'وقت العصر',
                        values: AsrMadhab.values,
                        label: (madhab) => madhab.arabic,
                        selected: _settings.madhab,
                        onPick: _settings.setMadhab,
                      ),
                    ),
                    _SettingRow(
                      label: 'شاشة الأذان',
                      icon: Icons.fullscreen,
                      value: _adhanProtectionSummary,
                      onTap: () {
                        _showAdhanProtectionSheet();
                      },
                    ),
                    const SizedBox(height: TarteelTokens.spaceMd),
                    Text(
                      'صوت التنبيه',
                      style: TextStyle(
                        fontFamily: TarteelTokens.headingFontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: TarteelTokens.spaceXs),
                    Wrap(
                      spacing: TarteelTokens.spaceXs,
                      children: [
                        for (final sound in PrayerSound.values)
                          ChoiceChip(
                            label: Text(sound.arabic),
                            selected: _settings.sound == sound,
                            onSelected: (_) async {
                              await _settings.setSound(sound);
                              await _sync();
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: TarteelTokens.spaceMd),
                    Text(
                      'المواقيت تُحسب على الجهاز بلا إنترنت. أصوات الأذان '
                      'تسجيلات حقيقية بترخيص مفتوح، ومصادرها وتراخيصها مكتوبة '
                      'في «عن التطبيق».',
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 12,
                        height: 1.5,
                        color: colors.outline,
                      ),
                    ),
                  ],
                ),
    );
  }

  /// صف صلاة بحالته (§٢٢). الحالة بتلوّن الصف نفسه، ومفيش علامة على المنقضي.
  Widget _prayerRow(PrayerName name, DateTime at) {
    final palette = context.tarteelPalette;
    final isPast = at.isBefore(_now);
    final next = _settings.nextPrayer(_now);
    final isNext = !isPast && next?.name == name;
    return SurfaceRow(
      title: name.arabic,
      subtitle: _label(at),
      titleColor:
          isPast ? palette.mutedText : (isNext ? palette.accent : palette.text),
      subtitleColor: isPast
          ? palette.mutedText
          : (isNext ? palette.accent : palette.secondaryText),
      titleBadge: isNext ? _nextBadge(palette) : null,
      trailing: MergeSemantics(
        child: Semantics(
          label: 'أذان ${name.arabic}',
          toggled: _settings.enabled.contains(name),
          child: Switch(
            value: _settings.enabled.contains(name),
            onChanged: (value) => _toggle(name, value),
          ),
        ),
      ),
    );
  }

  /// صف الشروق (§٢٢): بلا مفتاح أذان وبلا أي علامة. شروق منقضي بيصير
  /// `text.muted` كأي صف منقضي، وشروق لسه جاي `text.secondary` (`--sub`).
  Widget _sunriseRow(DateTime at) {
    final palette = context.tarteelPalette;
    final isPast = at.isBefore(_now);
    final color = isPast ? palette.mutedText : palette.secondaryText;
    return SurfaceRow(
      title: 'الشروق',
      subtitle: _label(at),
      titleColor: color,
      subtitleColor: color,
    );
  }

  Widget _nextBadge(TarteelPalette palette) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color:
              palette.accent.withValues(alpha: TarteelTokens.accentWashOpacity),
          borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
          border: Border.all(color: palette.accent.withValues(alpha: 0.22)),
        ),
        child: Text(
          'القادمة',
          style: TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: palette.accent,
          ),
        ),
      );
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.label,
    required this.value,
    required this.onTap,
    this.icon,
  });

  /// أيقونة ١٧dp في البداية، زي كل صفوف الإعدادات (قاعدة ١٥ ديسمبر ٢٠٢٦):
  /// أيقونة · عنوان · (قيمة وسهم) — مفيش صف من غير أيقونة.
  final IconData? icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // صف الإعدادات بقى من لغة الأسطح: ٥٢dp، قرص ٢٧ للأيقونة، خط فاصل ١dp.
    // قبل كده كان ListTile بارتفاع متغيّر وأيقونة عريانة.
    return SurfaceRow(
      title: label,
      subtitle: value,
      leading: icon == null ? null : Icon(icon, size: 17),
      trailing: const DrillChevron(size: 14),
      onTap: onTap,
      drawDivider: false,
    );
  }
}

/// حالة حماية واحدة في شيت «حماية الأذان».
enum _ProtectionState { done, needed, unknown }

class _ProtectionItem {
  _ProtectionItem({
    required this.title,
    required this.state,
    required this.note,
    required this.onTap,
  });

  final String title;
  final _ProtectionState state;
  final String note;
  final VoidCallback onTap;
}

/// شارة حالة: ✓ مفعّلة · محتاجة تفعيل · اضغط للفحص.
class _ProtectionBadge extends StatelessWidget {
  const _ProtectionBadge({required this.state});

  final _ProtectionState state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (label, icon, color) = switch (state) {
      _ProtectionState.done => ('مفعّلة', Icons.check_circle, colors.primary),
      _ProtectionState.needed => (
          'محتاجة تفعيل',
          Icons.error_outline,
          colors.error,
        ),
      _ProtectionState.unknown => (
          'اضغط للفحص',
          Icons.help_outline,
          colors.outline,
        ),
    };
    return Semantics(
      label: 'الحالة: $label',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// نص حالة فشل التجهيز — في مكان واحد عشان التصميم لما يحدد الصيغة
/// النهائية يتغيّر هنا بس.
const String kPrayerInitErrorTitle = 'تعذّر تجهيز المواقيت';
const String kPrayerInitErrorBody =
    // §٢٦ سطر ٩٢٧: النص يسمّي اللي فشل فعلًا (التجهيز) لا الشبكة ولا الموقع،
    // ويقول للمستخدم إن المعروض ما زال صالحًا — الخطأ لا يمحو بيانات صحيحة.
    'لم يكتمل التجهيز: خدمة في النظام لم تستجب عند بدء التشغيل. '
    'المواقيت أدناه محفوظة، وهي صحيحة لهذا اليوم.';
const String kPrayerInitRetry = 'إعادة المحاولة';

class _PrayerInitError extends StatelessWidget {
  const _PrayerInitError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(TarteelTokens.spaceLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 32, color: colors.error),
            const SizedBox(height: TarteelTokens.spaceSm),
            Text(
              kPrayerInitErrorTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            Text(
              kPrayerInitErrorBody,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 13,
                height: 1.6,
                color: colors.outline,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceMd),
            FilledButton(
              onPressed: onRetry,
              child: const Text(kPrayerInitRetry),
            ),
          ],
        ),
      ),
    );
  }
}
