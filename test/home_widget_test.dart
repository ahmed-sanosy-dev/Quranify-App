// عيب ٥ (١٠ ديسمبر ٢٠٢٦): الودجت لازم يعرض آخر آية محفوظة فورًا، ولو مفيش
// آية مضمّنة في الودجت نفسه — مش رسالة «افتح التطبيق».
//
// عيب (١٣ ديسمبر ٢٠٢٦، قياس المحاكي): نص الودجت كان بيتحسب في Dart من حزمة
// `quran` فطلع مختلف في علامتين تشكيل عن نص صفحة القراءة. دلوقتي Dart بيطلب
// `refresh` بس، والنص بيتجاب في الـnative من نفس أصل الصفحة.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:quran_fi/services/home_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// يسجّل نداءات قناة الودجت ويرجّع رد ثابت.
  ({List<MethodCall> calls, HomeWidgetBridge bridge}) recorder(
    String name, {
    Object? Function(MethodCall call)? reply,
  }) {
    final channel = MethodChannel(name);
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return reply?.call(call) ?? true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    return (calls: calls, bridge: HomeWidgetBridge(channel: channel));
  }

  test('التحديث التلقائي عند الفتح يطلب إعادة حساب الودجت', () async {
    final r = recorder('tarteel/widget');

    final ok = await syncHomeWidgetOnStartup(bridge: r.bridge);

    expect(ok, isTrue);
    expect(r.calls, hasLength(1));
    expect(r.calls.single.method, 'refresh');
  });

  test('فتح التطبيق بيطلب تحديث الودجت قبل runApp', () async {
    final r = recorder('tarteel/widget_publish');

    final ok = await publishWidgetPayload(bridge: r.bridge);

    expect(ok, isTrue);
    expect(r.calls.map((c) => c.method), everyElement('refresh'));
  });

  test('Dart ما بيبعتش نص الآية للودجت — النص من مصدر الصفحة في الـnative',
      () async {
    final r = recorder('tarteel/widget_no_body');

    await publishWidgetPayload(bridge: r.bridge);

    expect(r.calls, isNotEmpty);
    for (final call in r.calls) {
      expect(call.method, isNot('update'),
          reason: 'أي نص بيتبعت من Dart بيرجع يفرّق عن نص صفحة القراءة');
      expect(call.arguments, isNull);
    }
  });

  test('فشل الكتابة ما بيكسرش فتح التطبيق', () async {
    final r = recorder('tarteel/widget_publish_fail',
        reply: (_) => throw PlatformException(code: 'nope'));

    final ok = await publishWidgetPayload(
      bridge: r.bridge,
      timeout: Duration.zero,
    );

    expect(ok, isFalse);
  });

  test('لو التحديث فشل مرة، بيتعاد مرة تانية بدل ما الودجت يفضل افتراضي',
      () async {
    var attempt = 0;
    final r = recorder('tarteel/widget_retry', reply: (call) {
      attempt++;
      if (attempt == 1) throw PlatformException(code: 'not_ready');
      return true;
    });

    final ok = await syncHomeWidgetOnStartup(
      bridge: r.bridge,
      retryDelay: Duration.zero,
    );

    expect(ok, isTrue, reason: 'المحاولة التانية نجحت');
    expect(r.calls, hasLength(2), reason: 'محاولة تانية واحدة بس');
  });

  test('takePendingVerse بتقرا الأرقام وترفض اللي مش صالح', () async {
    Future<WidgetVerseTarget?> read(Object? response) async {
      const channel = MethodChannel('tarteel/widget_probe');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => response);
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });
      return HomeWidgetBridge(channel: channel).takePendingVerse();
    }

    expect(await read(<String, dynamic>{'surah': 2, 'ayah': 255}),
        const WidgetVerseTarget(surah: 2, ayah: 255));
    expect(await read(null), isNull);
    expect(await read(<String, dynamic>{'surah': 0, 'ayah': 0}), isNull);
    expect(await read(<String, dynamic>{'surah': 115, 'ayah': 1}), isNull);
    expect(await read(<String, dynamic>{'surah': '2', 'ayah': '3'}), isNull);
  });

  test('فشل القناة بيتسجل باسمه بدل ما يرجع null في صمت', () async {
    // القناة مش مسجّلة خالص في الاختبار ده ⇒ MissingPluginException.
    const channel = MethodChannel('tarteel/widget_missing');
    final bridge = HomeWidgetBridge(channel: channel);

    final target = await bridge.takePendingVerse();

    expect(target, isNull);
    expect(bridge.lastError, contains('MissingPluginException'),
        reason: 'ده بالظبط اللي كان بيضيّع العيب أسبوع');
  });

  test('سبب الفشل بيتسجل بدل ما يضيع', () async {
    final r = recorder('tarteel/widget_fail',
        reply: (_) => throw PlatformException(
            code: 'update_failed', message: 'prefs locked'));

    final ok = await syncHomeWidgetOnStartup(bridge: r.bridge);

    expect(ok, isFalse);
    expect(r.bridge.lastError, contains('update_failed'));
  });

  test('الودجت فيه آية مضمّنة، ومفيش رسالة «افتح التطبيق»', () {
    final strings =
        File('android/app/src/main/res/values/strings.xml').readAsStringSync();
    expect(strings, contains('widget_default_body'));
    expect(strings, contains('widget_default_footer'));

    final provider = File(
            'android/app/src/main/kotlin/com/tarteel/app/TarteelWidgetProvider.kt')
        .readAsStringSync();
    expect(provider, contains('widget_default_body'));
    expect(provider, isNot(contains('افتح التطبيق')));

    final layout =
        File('android/app/src/main/res/layout/tarteel_widget.xml').readAsStringSync();
    expect(layout, isNot(contains('افتح التطبيق')));
  });
}
