// عيب R4-١٠: رسالة رفض إذن الإشعارات لازم تدّي المستخدم طريق لإعدادات الجهاز.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/system_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = SystemSettings.channel;

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('زرار «افتح الإعدادات» بينادي شاشة إعدادات إشعارات التطبيق', () async {
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return true;
    });

    final opened = await const SystemSettings().openNotificationSettings();

    expect(opened, isTrue);
    expect(calls, <String>['openNotificationSettings']);
  });

  test('لو القناة مش موجودة (نسخة قديمة) بترجع false بدل ما ترمي', () async {
    final opened = await const SystemSettings().openNotificationSettings();
    expect(opened, isFalse);
  });
}
