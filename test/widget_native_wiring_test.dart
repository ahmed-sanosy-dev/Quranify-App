// حراسة الربط الأصلي: العيب اللي ضيّع أسبوع كان سطر واحد في الـmanifest.
//
// عيب (١٣ ديسمبر ٢٠٢٦، مقاس): الـmanifest كان بيشغّل
// `com.ryanheise.audioservice.AudioServiceActivity` مباشرة، و`MainActivity`
// (اللي بتسجّل قناة `tarteel/widget`) ما كانتش موجودة فيه — فكل نداء من Dart
// كان بيرمي MissingPluginException في صمت، والـprefs فضلت ٠ بايت.
//
// الاختبارات هنا بتقرا ملفات المشروع وتتأكد إن الربط لسه موجود، لأن أي تراجع
// فيه بيرجّع نفس العيب من غير ما أي اختبار Dart تاني يحس.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: '$path مش موجود');
  return file.readAsStringSync();
}

void main() {
  test('الـmanifest بيشغّل MainActivity، مش AudioServiceActivity مباشرة', () {
    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, contains('android:name="com.tarteel.app.MainActivity"'),
        reason: 'من غير كده قناة tarteel/widget مش موجودة أصلًا');
    expect(
        manifest,
        isNot(contains(
            'android:name="com.ryanheise.audioservice.AudioServiceActivity"')),
        reason: 'الـactivity لازم تكون MainActivity عشان تسجّل القناة');
    // لازم تفضل شايلة شاشة البداية والـintent الرئيسي زي ما كانت.
    expect(manifest, contains('android.intent.action.MAIN'));
    expect(manifest, contains('android.intent.category.LAUNCHER'));
    expect(manifest, contains('android:launchMode="singleTop"'));
  });

  test('MainActivity بتورّث AudioServiceActivity عشان المشغّل يفضل شغال', () {
    final activity =
        _read('android/app/src/main/kotlin/com/tarteel/app/MainActivity.kt');
    expect(activity, contains('class MainActivity : AudioServiceActivity()'));
    expect(activity, contains('super.configureFlutterEngine(flutterEngine)'),
        reason: 'من غير الـsuper المشغّل ما بيرتبطش');
    expect(activity, contains('"tarteel/widget"'));
  });

  test('هاندلر update بيسجّل أول سطر قبل أي قراءة', () {
    final activity =
        _read('android/app/src/main/kotlin/com/tarteel/app/MainActivity.kt');
    final updateIndex = activity.indexOf('"update" -> {');
    expect(updateIndex, greaterThan(0));
    final firstLines = activity.substring(updateIndex, updateIndex + 700);
    expect(firstLines, contains('update called body_len='),
        reason: 'لازم يبان في اللوج إن النداء وصل للـnative');
  });

  test('onNewIntent بيبلّغ Dart بـonWidgetVerse (الحالة الساخنة)', () {
    final activity =
        _read('android/app/src/main/kotlin/com/tarteel/app/MainActivity.kt');
    expect(activity, contains('override fun onNewIntent'));
    expect(activity, contains('invokeMethod("onWidgetVerse"'));
    final dart = _read('lib/services/home_widget.dart');
    expect(dart, contains("call.method != 'onWidgetVerse'"));
    final main = _read('lib/main.dart');
    expect(main, contains('listenForWidgetVerse'));
  });

  test('الودجت بيحسب آية اليوم ويكتب الـprefs بنفسه', () {
    final provider = _read(
        'android/app/src/main/kotlin/com/tarteel/app/TarteelWidgetProvider.kt');
    expect(provider, contains('DailyVerseNative.choose('));
    expect(provider, contains('choice.needsWrite'));
    expect(provider, contains('prefs.edit()'),
        reason: 'لو الـprefs فاضية الودجت بيكتبها بنفسه');
    expect(provider, contains('prefs written by widget'));
    expect(provider, contains('val surah = payload.surah'),
        reason: 'أرقام الـintent من الآية المعروضة مش من موارد ثابتة');
  });

  test('Dart بيطلب refresh والنص بيتجاب في الـnative من أصل الصفحة', () {
    final activity =
        _read('android/app/src/main/kotlin/com/tarteel/app/MainActivity.kt');
    expect(activity, contains('"refresh" -> {'));
    final bridge = _read('lib/services/home_widget.dart');
    expect(bridge, contains("invokeMethod<void>('refresh')"));
    expect(bridge, isNot(contains("invokeMethod<void>('update'")),
        reason: 'مفيش نص آية بيتكتب من Dart — مصدر واحد للنص في الـnative');
    final generated = _read(
        'android/app/src/main/kotlin/com/tarteel/app/DailyVerseNative.kt');
    expect(generated, contains('TEXT_VERSION'));
    final provider = _read(
        'android/app/src/main/kotlin/com/tarteel/app/TarteelWidgetProvider.kt');
    expect(provider, contains('KEY_TEXT_VERSION'),
        reason: 'من غير البصمة المحفوظ القديم ما بيتجددش أبدًا');
  });

  test('مفيش طريق تاني يكتب نص في الودجت', () {
    final files = <String>[
      'lib/services/home_widget.dart',
      'lib/main.dart',
      'lib/pages/settings_page.dart',
      'android/app/src/main/kotlin/com/tarteel/app/MainActivity.kt',
      'android/app/src/main/kotlin/com/tarteel/app/TarteelWidgetProvider.kt',
    ];
    for (final path in files) {
      final source = _read(path);
      expect(source, isNot(contains('updateWidget')),
          reason: '$path لسه بيستخدم واجهة تحديث تانية');
    }
    // النص الافتراضي من strings.xml بيتقرا جوه فرع الجدول الفاضي بس.
    final generated = _read(
        'android/app/src/main/kotlin/com/tarteel/app/DailyVerseNative.kt');
    final emptyBranch = generated.indexOf('if (table.isEmpty())');
    expect(emptyBranch, greaterThan(0));
    final defaultUse = generated.indexOf('Payload(defaultTitle, defaultBody');
    expect(defaultUse, greaterThan(emptyBranch),
        reason: 'الافتراضي لازم يكون جوّه فرع الجدول الفاضي');
    expect(generated.split('defaultBody').length - 1, 2,
        reason: 'الافتراضي بيتستعمل في مكان واحد بس (احتياطي الجدول الفاضي)');
  });

  test('جدول الـnative متولّد من مصدر Dart', () {
    final generated = _read(
        'android/app/src/main/kotlin/com/tarteel/app/DailyVerseNative.kt');
    expect(generated, contains('ملف مولَّد'));
    expect(generated, contains('tool/sync_daily_verses.dart'));
    expect(_read('tool/sync_daily_verses.dart'), contains('renderKotlin'));
  });

  test('الشروق بيتحفظ مع باقي المواقيت (مش `--:--` في الودجت)', () {
    final activity =
        File('android/app/src/main/kotlin/com/tarteel/app/MainActivity.kt')
            .readAsStringSync();
    final loop = RegExp(r'listOf\("fajr", "sunrise", "dhuhr"')
        .allMatches(activity)
        .length;
    expect(loop, greaterThanOrEqualTo(2),
        reason: 'النهارده وبكرة الاتنين لازم يشيلوا الشروق');
  });
}
