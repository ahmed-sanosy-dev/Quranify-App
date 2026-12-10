// عيب ٥ (١٠ ديسمبر ٢٠٢٦): الودجت لازم يعرض آخر آية محفوظة فورًا، ولو مفيش
// آية مضمّنة في الودجت نفسه — مش رسالة «افتح التطبيق».
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/home_widget.dart';
import 'package:quran_fi/services/quran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
  });

  test('التحديث التلقائي عند الفتح يرسل آية اليوم للودجت', () async {
    const channel = MethodChannel('tarteel/widget');
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final ok = await syncHomeWidgetOnStartup(
      bridge: HomeWidgetBridge(channel: channel),
      mushaf: mushaf,
      now: DateTime(2026, 12, 10),
    );

    expect(ok, isTrue);
    expect(calls, hasLength(1));
    expect(calls.single.method, 'update');
    final args = calls.single.arguments as Map;
    expect((args['body'] as String).isNotEmpty, isTrue);
    expect(args['title'], 'آية اليوم');
    expect(args['footer'], contains('آية'));
  });

  test('سبب الفشل بيتسجل بدل ما يضيع', () async {
    const channel = MethodChannel('tarteel/widget_fail');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'update_failed', message: 'prefs locked');
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final bridge = HomeWidgetBridge(channel: channel);
    final ok = await syncHomeWidgetOnStartup(
      bridge: bridge,
      mushaf: mushaf,
      now: DateTime(2026, 12, 10),
    );

    expect(ok, isFalse);
    expect(bridge.lastError, contains('update_failed'));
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
