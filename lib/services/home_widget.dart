import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import 'package:flutter/services.dart';
import 'package:quran/quran.dart' as quran;

import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/daily_verses.dart';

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

/// آية اليوم: الاختيار من جدول ثابت في الكود (`DailyVerses`)، والنص من حزمة
/// `quran`.
///
/// لا عشوائية: نفس التاريخ يعطي نفس الآية على كل جهاز، ومفيش تحميل مصحف ولا
/// إنترنت — الدالة دي متزامنة ورخيصة، فتقدر تكتب في الودجت **قبل** `runApp`
/// من غير ما تنتظر أي ملف.
class DailyVerse {
  const DailyVerse._();

  static ({int surah, int ayah}) pick(DateTime date) =>
      DailyVerses.pickForDate(date);

  /// محتوى الودجت لآية اليوم.
  static HomeWidgetPayload payloadFor(DateTime date) {
    final verse = DailyVerses.pickForDate(date);
    return HomeWidgetPayload(
      title: 'آية اليوم',
      body: quran.getVerse(verse.surah, verse.ayah),
      footer: '${quran.getSurahNameArabic(verse.surah)} · '
          'آية ${arabicDigits(verse.ayah)}',
      surah: verse.surah,
      ayah: verse.ayah,
    );
  }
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

  Future<bool> update(HomeWidgetPayload payload) async {
    try {
      await _channel.invokeMethod<void>('update', payload.toMap());
      lastError = null;
      developer.log('widget update ok len=${payload.body.length}',
          name: 'tarteel.widget');
      return true;
    } on MissingPluginException catch (error) {
      lastError = 'MissingPluginException: ${error.message}';
      developer.log('widget update failed: $lastError',
          name: 'tarteel.widget', error: error);
      return false;
    } on PlatformException catch (error) {
      lastError = '${error.code}: ${error.message}';
      developer.log('widget update failed: $lastError',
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
      final raw = await _channel.invokeMapMethod<String, dynamic>(
          'takePendingVerse');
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

/// يكتب محتوى الودجت مرة واحدة عند فتح التطبيق، **بانتظار** النتيجة.
///
/// عيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي): التحديث كان جوه `addPostFrameCallback`
/// وسط مهام بدء تانية، و`/data/data/.../shared_prefs/tarteel_widget.xml` فضل
/// مش موجود — يعني الودجت عمره ما استلم آية اليوم ولا سورة/آية للدوس.
///
/// دلوقتي بيتنادى في `main()` قبل `runApp` وبانتظار النتيجة (بمهلة قصوى عشان
/// ما يعلّقش فتح التطبيق)، وأي فشل بيتسجل ويرجع false بدل ما يرمي.
Future<bool> publishWidgetPayload({
  HomeWidgetBridge? bridge,
  DateTime? now,
  Duration timeout = const Duration(seconds: 5),
}) async {
  final target = bridge ?? HomeWidgetBridge();
  final moment = now ?? DateTime.now();
  // كتابة فورية لآية اليوم نفسها: `tarteel_widget.xml` ما يفضلش ٠ بايت لو
  // تحميل المصحف اتأخر (قياس ١٢ ديسمبر ٢٠٢٦: الملف مش موجود خالص)، والودجت
  // ما يفضلش على آية ثابتة (قياس ١٣ ديسمبر ٢٠٢٦: أول كتابة كانت «ترتيل» ٩٤:٦
  // كل يوم). النص هنا من الحزمة، فمفيش أي ملف بيتحمّل.
  try {
    final seeded = await target.update(DailyVerse.payloadFor(moment));
    developer.log('widget payload seeded=$seeded', name: 'tarteel.widget');
  } catch (error) {
    developer.log('widget payload seed failed: $error', name: 'tarteel.widget');
  }
  try {
    final ok = await syncHomeWidgetOnStartup(
      bridge: target,
      now: moment,
    ).timeout(timeout);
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
/// يدوس زر التحديث بنفسه. دلوقتي أول فتح بيحفظ آية اليوم في الودجت تلقائيًا.
Future<bool> syncHomeWidgetOnStartup({
  HomeWidgetBridge? bridge,
  DateTime? now,
  Duration retryDelay = const Duration(seconds: 2),
}) async {
  try {
    developer.log('startup widget sync begin', name: 'tarteel.widget');
    final payload = DailyVerse.payloadFor(now ?? DateTime.now());
    developer.log(
      'startup widget sync payload ${payload.surah}:${payload.ayah} len=${payload.body.length}',
      name: 'tarteel.widget',
    );
    final target = bridge ?? HomeWidgetBridge();
    var ok = await target.update(payload);
    if (!ok) {
      // محاولة تانية: أول نداء بعد فتح التطبيق ممكن يسبق جاهزية القناة
      // الأصلية، والودجت يفضل على النص الافتراضي («ترتيل»).
      developer.log('startup widget sync retry after: ${target.lastError}',
          name: 'tarteel.widget');
      await Future<void>.delayed(retryDelay);
      ok = await target.update(payload);
    }
    developer.log('startup widget sync ok=$ok', name: 'tarteel.widget');
    return ok;
  } catch (error, stack) {
    developer.log('startup widget sync failed: $error',
        name: 'tarteel.widget', error: error, stackTrace: stack);
    return false;
  }
}
