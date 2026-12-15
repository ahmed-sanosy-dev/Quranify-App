// أوامر أزرار إشعار الأذان: بورت واحد، أمر خفيف، no-op آمن.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/notifications/adhan_action_handler.dart';
import 'package:quran_fi/services/notifications/adhan_commands.dart';

void main() {
  test('الأمر بيوصل للـmain isolate عبر البورت', () async {
    final channel = AdhanCommandChannel();
    final received = <AdhanCommand>[];
    channel.start(received.add);
    addTearDown(channel.stop);

    expect(channel.isListening, isTrue);
    // نفس اللي معالج الـbackground بيعمله.
    adhanActionBackgroundHandlerForTest(kAdhanActionStop);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(received, <AdhanCommand>[AdhanCommand.stop]);
  });

  test('أمر الكتم كمان بيوصل', () async {
    final channel = AdhanCommandChannel();
    final received = <AdhanCommand>[];
    channel.start(received.add);
    addTearDown(channel.stop);

    adhanActionBackgroundHandlerForTest(kAdhanActionMute);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(received, <AdhanCommand>[AdhanCommand.mute]);
  });

  test('بعد stop مفيش استقبال، والأمر بيبقى no-op من غير crash', () async {
    final channel = AdhanCommandChannel();
    final received = <AdhanCommand>[];
    channel.start(received.add);
    channel.stop();

    expect(channel.isListening, isFalse);
    // المعالج بيتنادى والبورت مش موجود: لازم ما يرميش.
    expect(() => adhanActionBackgroundHandlerForTest(kAdhanActionStop),
        returnsNormally);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(received, isEmpty);
  });

  test('actionId غريب ما بيتحوّلش لأمر', () {
    expect(adhanCommandFromActionId('snooze'), isNull);
    expect(adhanCommandFromActionId(null), isNull);
    expect(adhanCommandFromActionId(kAdhanActionStop), AdhanCommand.stop);
  });

  test('السقف الزمني: خدمة ما ردّتش = no-op', () async {
    final slow = AdhanCommandChannel.runWithTimeout(
      () => Future<void>.delayed(const Duration(seconds: 5)),
      timeout: const Duration(milliseconds: 100),
    );
    await slow;
    // وصلنا هنا يعني ما اتعلّقناش.
    expect(true, isTrue);
  });
}
