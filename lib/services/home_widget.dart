import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import 'package:flutter/services.dart';
import 'package:quran_fi/services/hijri_date.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/widget_prayer_payload.dart';

/// محتوى الودجت كما سيظهر على شاشة الهوم.
class HomeWidgetPayload {
  const HomeWidgetPayload({
    required this.title,
    required this.body,
    required this.footer,
    this.surah = 0,
    this.ayah = 0,
  });

  final String title;
  final String body;
  final String footer;

  /// رقم السورة والآية: الودجت بيدوس عليه فيفتح صفحة القراءة على نفس الآية.
  /// صفر معناه «مفيش آية محددة» (الودجت يفتح التطبيق عادي).
  final int surah;
  final int ayah;

  Map<String, Object> toMap() => <String, Object>{
        'title': title,
        'body': body,
        'footer': footer,
        'surah': surah,
        'ayah': ayah,
      };

  @override
  bool operator ==(Object other) =>
      other is HomeWidgetPayload &&
      other.title == title &&
      other.body == body &&
      other.footer == footer &&
      other.surah == surah &&
      other.ayah == ayah;

  @override
  int get hashCode => Object.hash(title, body, footer, surah, ayah);

  @override
  String toString() =>
      'HomeWidgetPayload($title | $body | $footer | $surah:$ayah)';
}

/// آية مستنية تفتح من الودجت.
class WidgetVerseTarget {
  const WidgetVerseTarget({required this.surah, required this.ayah});

  final int surah;
  final int ayah;

  @override
  bool operator ==(Object other) =>
      other is WidgetVerseTarget && other.surah == surah && other.ayah == ayah;

  @override
  int get hashCode => Object.hash(surah, ayah);

  @override
  String toString() => 'WidgetVerseTarget($surah:$ayah)';
}

/// جسر الودجت مع الشغل الأصلي على أندرويد.
///
/// لا شيء يحدث على المنصات التي لا ودجت فيها (الويب والاختبارات): الاستدعاء
/// يرجع false بدل أن يرمي، فالواجهة تتصرف بهدوء.
class HomeWidgetBridge {
  HomeWidgetBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'tarteel/widget';

  final MethodChannel _channel;

  /// سبب آخر فشل — يُعرض في اللوج ويسهّل تشخيص «تعذّر تحديث الودجت».
  String? lastError;

  // مفيش `update` بتبعت نص من Dart: النص بيتجاب في الـnative من نفس أصل
  // صفحة القراءة (قياس ١٣ ديسمبر ٢٠٢٦: النص اللي كان جاي من Dart اختلف عن
  // الصفحة في علامتين تشكيل). الدالة اللي تحت بتطلب إعادة حساب بس.

  /// يطلب من الـlauncher تثبيت الودجت على الشاشة الرئيسية.
  ///
  /// `false` معناها إن الـlauncher مش بيدعم الطلب (أو المنصة مش أندرويد)،
  /// وساعتها الواجهة بتسيب التعليمات المكتوبة للمستخدم.
  Future<bool> requestPin() async {
    try {
      final ok = await _channel.invokeMethod<bool>('requestPin');
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (error) {
      lastError = '${error.code}: ${error.message}';
      return false;
    }
  }

  /// يطلب من الـnative يعيد حساب محتوى الودجت ويكتبه لو فاضي أو قديم.
  ///
  /// النص ما بيتبعتش من هنا: الـnative بياخده من جدوله المضمّن، وهو نفس نص
  /// صفحة القراءة (مولَّد من `assets/quran/quran-uthmani.txt`). كده فيه مصدر
  /// واحد للآية في التطبيق كله.
  Future<bool> refresh() async {
    try {
      await _channel.invokeMethod<void>('refresh');
      lastError = null;
      developer.log('widget refresh ok', name: 'tarteel.widget');
      return true;
    } on MissingPluginException catch (error) {
      lastError = 'MissingPluginException: ${error.message}';
      developer.log('widget refresh FAILED $lastError',
          name: 'tarteel.widget', error: error);
      return false;
    } on PlatformException catch (error) {
      lastError = '${error.code}: ${error.message}';
      developer.log('widget refresh FAILED $lastError',
          name: 'tarteel.widget', error: error);
      return false;
    }
  }

  /// يطلب من الـnative يعيد رسم كل الودجتات بعد تغيير الثيم.
  ///
  /// مفيش ألوان بتتبعت من هنا: التطبيق بيحفظ معرّف الثيم في التفضيلات،
  /// والـnative بيقرا نفس المفتاح في لحظة الرسم (`WidgetTheme`). لو ألوان
  /// اتبعتت من هنا كمان، يبقى فيه مصدرين للاختيار وواحد فيهم هيكذب.
  Future<bool> refreshWidgets() async {
    try {
      await _channel.invokeMethod<void>('refreshWidgets');
      lastError = null;
      return true;
    } on MissingPluginException catch (error) {
      lastError = 'MissingPluginException: ${error.message}';
      developer.log('widget refreshWidgets skipped: $lastError',
          name: 'tarteel.widget');
      return false;
    } on PlatformException catch (error) {
      lastError = '${error.code}: ${error.message}';
      developer.log('widget refreshWidgets FAILED $lastError',
          name: 'tarteel.widget', error: error);
      return false;
    }
  }

  /// يكتب بيانات ودجت المواقيت (الصلاة الجاية والعدّاد والمواقيت) في الـnative.
  Future<bool> updatePrayer(Map<String, Object> data) async {
    try {
      await _channel.invokeMethod<void>('updatePrayer', data);
      lastError = null;
      developer.log('widget prayer ok next=${data['next_name']}',
          name: 'tarteel.widget');
      return true;
    } on MissingPluginException catch (error) {
      lastError = 'MissingPluginException: ${error.message}';
      developer.log('widget prayer FAILED $lastError',
          name: 'tarteel.widget', error: error);
      return false;
    } on PlatformException catch (error) {
      lastError = '${error.code}: ${error.message}';
      developer.log('widget prayer FAILED $lastError',
          name: 'tarteel.widget', error: error);
      return false;
    }
  }

  /// يستقبل نداء الـnative لما المستخدم يدوس على الودجت والتطبيق حي.
  ///
  /// عيب (١٣ ديسمبر ٢٠٢٦، مقاس): الحالة الساخنة كانت بتفتح صفحة المشغّل.
  /// الـnative بقى بينادي `onWidgetVerse` من `onNewIntent`، وده اللي بيوصل
  /// الضغطة لـDart بدل ما نعتمد على `resumed` اللي مش بيتبعت دايمًا.
  void listenForWidgetVerse({Future<void> Function()? onVerse}) {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'onWidgetVerse') return null;
      developer.log('widget verse event from native ${call.arguments}',
          name: 'tarteel.widget');
      final handler = onVerse;
      if (handler != null) await handler();
      return true;
    });
  }

  /// الآية اللي المستخدم داس عليها في الودجت (لو فيه واحدة مستنية).
  ///
  /// بتتنادى مرة واحدة عند فتح التطبيق: التنفيذ الأصلي بيرجّع سورة/آية
  /// الـintent اللي فتح التطبيق وبعدها بيمسحها، فما تتفتحش مرتين.
  Future<WidgetVerseTarget?> takePendingVerse() async {
    try {
      final raw =
          await _channel.invokeMapMethod<String, dynamic>('takePendingVerse');
      final surah = raw?['surah'];
      final ayah = raw?['ayah'];
      if (surah is! int || ayah is! int) return null;
      if (surah < 1 || surah > 114 || ayah < 1) return null;
      return WidgetVerseTarget(surah: surah, ayah: ayah);
    } on MissingPluginException catch (error) {
      // عيب (١٣ ديسمبر ٢٠٢٦): الفرع ده كان بيرجع null في صمت. القناة
      // `tarteel/widget` كانت غايبة فعلًا (MainActivity مش في الـmanifest)،
      // والسكوت هو اللي خلّى العيب يعيش. أي فشل في القناة لازم يبان باسمه.
      lastError = 'MissingPluginException: ${error.message}';
      developer.log('takePendingVerse FAILED $lastError',
          name: 'tarteel.widget', error: error);
      return null;
    } on PlatformException catch (error) {
      lastError = 'takePendingVerse ${error.code}: ${error.message}';
      developer.log('takePendingVerse failed: $lastError',
          name: 'tarteel.widget', error: error);
      return null;
    }
  }

  /// هل الودجت مدعوم على هذه المنصة؟
  ///
  /// على أندرويد نرجع `true` حتى لو القناة ما ردّتش (مثلاً قبل ما الـengine
  /// يجهز)، لأن الرسالة الخاطئة «الودجت متاح على أندرويد فقط» ظهرت للمستخدم
  /// وهو على أندرويد. الرسالة تُعرض فقط على المنصات اللي فعلاً مالهاش ودجت.
  Future<bool> isSupported() async {
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    try {
      final supported = await _channel.invokeMethod<bool>('isSupported');
      return supported ?? android;
    } on MissingPluginException catch (error) {
      lastError = 'isSupported: ${error.message}';
      developer.log('widget isSupported missing plugin: $lastError',
          name: 'tarteel.widget', error: error);
      return android;
    } on PlatformException catch (error) {
      lastError = 'isSupported ${error.code}: ${error.message}';
      developer.log('widget isSupported failed: $lastError',
          name: 'tarteel.widget', error: error);
      return android;
    }
  }
}

/// الآية المضمّنة في الودجت: نفس `widget_default_*` في `strings.xml`.
///
/// بتتكتب في الـprefs **فورًا** عند فتح التطبيق قبل تحميل المصحف، فالودجت ما
/// يفضلش بلا محتوى لو التحميل اتأخر أو فشل، والدوس بيفتح آية معروفة (٩٤:٦).
const HomeWidgetPayload kEmbeddedWidgetPayload = HomeWidgetPayload(
  title: 'ترتيل',
  body: 'إِنَّ مَعَ ٱلْعُسْرِ يُسْرًا',
  footer: 'الشرح · آية ٦',
  surah: 94,
  ayah: 6,
);

/// يطلب من الـnative تحديث الودجت مرة واحدة عند فتح التطبيق، **بانتظار** النتيجة.
///
/// عيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي): التحديث كان جوه `addPostFrameCallback`
/// وسط مهام بدء تانية، و`/data/data/.../shared_prefs/tarteel_widget.xml` فضل
/// مش موجود.
///
/// عيب (١٣ ديسمبر ٢٠٢٦، قياس المحاكي): النص كان بيتحسب في Dart من حزمة `quran`،
/// فطلع مختلف في علامتين تشكيل عن نص صفحة القراءة (`reading_page_has_body_exact=NO`).
/// دلوقتي Dart بيطلب تحديث بس، والـnative بياخد النص من نفس أصل الصفحة.
Future<bool> publishWidgetPayload({
  HomeWidgetBridge? bridge,
  Duration timeout = const Duration(seconds: 5),
}) async {
  final target = bridge ?? HomeWidgetBridge();
  try {
    final ok = await syncHomeWidgetOnStartup(bridge: target).timeout(timeout);
    developer.log('publish widget payload ok=$ok', name: 'tarteel.widget');
    return ok;
  } on TimeoutException catch (error) {
    developer.log('publish widget payload timed out: $error',
        name: 'tarteel.widget');
    return false;
  } catch (error, stack) {
    developer.log('publish widget payload failed: $error',
        name: 'tarteel.widget', error: error, stackTrace: stack);
    return false;
  }
}

/// يحدّث الودجت عند فتح التطبيق — بدون ما يحتاج المستخدم يفتح شاشة الإعدادات.
///
/// عيب ٥ (١٠ ديسمبر ٢٠٢٦): الودجت كان بيفضل على «افتح التطبيق» لحد ما المستخدم
/// يدوس زر التحديث بنفسه.
Future<bool> syncHomeWidgetOnStartup({
  HomeWidgetBridge? bridge,
  Duration retryDelay = const Duration(seconds: 2),
}) async {
  try {
    developer.log('startup widget sync begin', name: 'tarteel.widget');
    final target = bridge ?? HomeWidgetBridge();
    var ok = await target.refresh();
    if (!ok) {
      // محاولة تانية: أول نداء بعد فتح التطبيق ممكن يسبق جاهزية القناة.
      developer.log('startup widget sync retry after: ${target.lastError}',
          name: 'tarteel.widget');
      await Future<void>.delayed(retryDelay);
      ok = await target.refresh();
    }
    developer.log('startup widget sync ok=$ok', name: 'tarteel.widget');
    return ok;
  } catch (error, stack) {
    developer.log('startup widget sync failed: $error',
        name: 'tarteel.widget', error: error, stackTrace: stack);
    return false;
  }
}

/// ينشر بيانات ودجت المواقيت: الصلاة الجاية ووقتها والعدّاد والتاريخ الهجري.
///
/// الحساب كله هنا (نفس `PrayerSettings` اللي الشاشة بتستخدمه)، والـnative
/// بيرسم بس. بيتنادى عند فتح التطبيق وعند أي تغيير في المواقيت.
Future<bool> publishWidgetPrayer({
  HomeWidgetBridge? bridge,
  DateTime? now,
  PrayerSettings? settings,
}) async {
  final target = bridge ?? HomeWidgetBridge();
  try {
    final resolved = settings ?? PrayerSettings();
    await resolved.load();
    final moment = now ?? DateTime.now();
    final tomorrow = moment.add(const Duration(days: 1));
    final data = WidgetPrayerData.from(
      times: resolved.timesFor(moment),
      now: moment,
      hijri: HijriDate.fromGregorian(moment),
      // الشروق: خانة سادسة بلا أذان، ومش داخل في «الصلاة القادمة».
      sunrise: resolved.sunriseFor(moment),
      // بكرة كمان: الودجت بيقلب لوحده عند نص الليل من غير ما التطبيق يتفتح.
      tomorrow: WidgetPrayerData.from(
        times: resolved.timesFor(tomorrow),
        now: tomorrow,
        hijri: HijriDate.fromGregorian(tomorrow),
        sunrise: resolved.sunriseFor(tomorrow),
      ),
    );
    final ok = await target.updatePrayer(data.toMap());
    developer.log('publish widget prayer ok=$ok next=${data.next.arabic}',
        name: 'tarteel.widget');
    return ok;
  } catch (error, stack) {
    developer.log('publish widget prayer failed: $error',
        name: 'tarteel.widget', error: error, stackTrace: stack);
    return false;
  }
}
