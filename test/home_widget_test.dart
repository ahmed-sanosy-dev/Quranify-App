// اختبارات ودجت آية اليوم (FR-34).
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

  test('نفس اليوم يعطي نفس الآية، والأيام المختلفة تعطي آيات مختلفة', () {
    final a = DailyVerse.pick(mushaf, DateTime(2026, 12, 10));
    final b = DailyVerse.pick(mushaf, DateTime(2026, 12, 10, 23, 59));
    final c = DailyVerse.pick(mushaf, DateTime(2026, 12, 11));
    expect(a.key, b.key);
    expect(a.key, isNot(c.key));
  });

  test('آية اليوم تُقرأ من المصحف بالحرف وبأرقام هندية في السطر الأخير', () {
    final payload = DailyVerse.payloadFor(mushaf, DateTime(2026, 12, 10));
    final verse = DailyVerse.pick(mushaf, DateTime(2026, 12, 10));
    final surah = mushaf.surah(verse.surah)!;
    expect(payload.title, 'آية اليوم');
    expect(payload.body, verse.uthmani);
    expect(payload.footer, contains(surah.name));
    expect(RegExp(r'[0-9]').hasMatch(payload.footer), isFalse);
    expect(payload.footer, contains('آية'));
  });

  test('الجسر يرجع false بهدوء حيث لا ودجت (اختبارات/ويب)', () async {
    final bridge = HomeWidgetBridge(
      channel: const MethodChannel('tarteel/widget-test-missing'),
    );
    final payload = DailyVerse.payloadFor(mushaf, DateTime(2026, 12, 10));
    expect(await bridge.update(payload), isFalse);
    expect(await bridge.isSupported(), isFalse);
  });

  test('الجسر يرسل الحمولة الصحيحة إلى القناة', () async {
    const channel = MethodChannel('tarteel/widget-test');
    final sent = <String, dynamic>{};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      sent['method'] = call.method;
      sent['args'] = call.arguments;
      return true;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance
        .defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    final bridge = HomeWidgetBridge(channel: channel);
    final payload = DailyVerse.payloadFor(mushaf, DateTime(2026, 12, 10));
    expect(await bridge.update(payload), isTrue);
    expect(sent['method'], 'update');
    final args = sent['args'] as Map;
    expect(args['title'], payload.title);
    expect(args['body'], payload.body);
    expect(args['footer'], payload.footer);
  });
}
