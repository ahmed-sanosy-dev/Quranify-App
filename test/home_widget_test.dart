// عيب ٥ (١٠ ديسمبر ٢٠٢٦): الودجت لازم يعرض آخر آية محفوظة فورًا، ولو مفيش
// آية مضمّنة في الودجت نفسه — مش رسالة «افتح التطبيق».
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran/quran.dart' as quran;

import 'package:quran_fi/services/daily_verses.dart';
import 'package:quran_fi/services/home_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  test('الودجت بياخد سورة وآية عند الفتح (قبل runApp)', () async {
    const channel = MethodChannel('tarteel/widget_publish');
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

    final ok = await publishWidgetPayload(
      bridge: HomeWidgetBridge(channel: channel),
      now: DateTime(2026, 12, 13),
    );

    expect(ok, isTrue);
    // كتابة فورية لآية اليوم + كتابة تانية بعدها: آخر واحدة هي اللي تهم.
    final args = calls.last.arguments as Map;
    expect(args['surah'] as int, inInclusiveRange(1, 114),
        reason: 'من غير سورة الودجت مش هيعرف يفتح آية');
    expect(args['ayah'] as int, greaterThan(0));
    expect(args['title'], 'آية اليوم');
  });

  test('الـprefs بتتكتب فورًا بآية اليوم من غير ما تحمّل أي ملف', () async {
    const channel = MethodChannel('tarteel/widget_seed');
    final calls = <Map>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.arguments as Map);
      return true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    await publishWidgetPayload(
      bridge: HomeWidgetBridge(channel: channel),
      now: DateTime(2026, 12, 13),
    );

    expect(calls.length, greaterThanOrEqualTo(2),
        reason: 'كتابة فورية + كتابة آية اليوم');
    final pick = DailyVerses.pickForDate(DateTime(2026, 12, 13));
    expect(calls.first['surah'], pick.surah,
        reason: 'أول كتابة هي آية اليوم نفسها، ومحتواها من الحزمة مش من ملف');
    expect(calls.first['ayah'], pick.ayah);
    expect(calls.last['title'], 'آية اليوم');
  });

  // عيب (١٣ ديسمبر ٢٠٢٦): أول كتابة للودجت عند الفتح كانت الآية المضمّنة
  // الثابتة (٩٤:٦) بعنوان «ترتيل». معنى كده إن الودجت بيعرض نفس الآية كل يوم
  // لحد ما تحميل المصحف ينجح، ولو التحميل فشل ما بيتغيّرش أبدًا. المطلوب: أول
  // كتابة تكون آية اليوم نفسها، فمحتواها ما يعتمدش على تحميل أي ملف.
  test('أول كتابة للودجت عند الفتح هي آية اليوم، مش آية ثابتة', () async {
    const channel = MethodChannel('tarteel/widget_daily_first');
    final calls = <Map>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.arguments as Map);
      return true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    await publishWidgetPayload(
      bridge: HomeWidgetBridge(channel: channel),
      now: DateTime(2026, 12, 13),
    );

    expect(calls.first['title'], 'آية اليوم',
        reason: 'أول كتابة هي اللي الودجت بيعرضها لو أي خطوة بعدها فشلت');
    final pick = DailyVerses.pickForDate(DateTime(2026, 12, 13));
    expect(calls.first['surah'], pick.surah);
    expect(calls.first['ayah'], pick.ayah);
    expect(calls.first['body'], quran.getVerse(pick.surah, pick.ayah),
        reason: 'النص نفسه من حزمة quran، مش آية مضمّنة ثابتة');
    expect(calls.first['footer'], contains('آية'));
  });

  test('فشل الكتابة ما بيكسرش فتح التطبيق', () async {
    const channel = MethodChannel('tarteel/widget_publish_fail');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'nope');
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final ok = await publishWidgetPayload(
      bridge: HomeWidgetBridge(channel: channel),
      now: DateTime(2026, 12, 13),
      timeout: Duration.zero,
    );

    expect(ok, isFalse);
  });

  test('لو التحديث فشل مرة، بيتعاد مرة تانية بدل ما الودجت يفضل افتراضي',
      () async {
    const channel = MethodChannel('tarteel/widget_retry');
    var calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls++;
      if (calls == 1) {
        throw PlatformException(code: 'not_ready', message: 'القناة لسه');
      }
      return true;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final ok = await syncHomeWidgetOnStartup(
      bridge: HomeWidgetBridge(channel: channel),
      now: DateTime(2026, 12, 13),
      retryDelay: Duration.zero,
    );

    expect(ok, isTrue, reason: 'المحاولة التانية نجحت');
    expect(calls, 2, reason: 'محاولة تانية واحدة بس');
  });

  test('آية اليوم بتبعت السورة والآية للودجت', () async {
    final payload = DailyVerse.payloadFor(DateTime(2026, 12, 13));
    final map = payload.toMap();

    expect(map['surah'], isA<int>());
    expect(map['ayah'], isA<int>());
    expect(map['surah'] as int, inInclusiveRange(1, 114));
    expect(map['ayah'] as int, greaterThan(0));
    expect(map['surah'], payload.surah);
    expect(map['ayah'], payload.ayah);
    expect(map['title'], 'آية اليوم');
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
