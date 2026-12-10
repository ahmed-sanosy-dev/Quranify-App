// تذكير الورد (FR-31): القيم الافتراضية والحفظ والرجوع بعد إعادة التشغيل.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('الافتراضي ٨ مساءً ومقفول', () async {
    final settings = ReminderSettings();
    await settings.load();
    expect(settings.hour, 20);
    expect(settings.minute, 0);
    expect(settings.enabled, isFalse);
    expect(settings.label, '8:00 م');
  });

  test('تغيير الوقت يُحفظ ويرجع بعد إعادة التشغيل', () async {
    final settings = ReminderSettings();
    await settings.setTime(hour: 6, minute: 30);

    final reloaded = ReminderSettings();
    await reloaded.load();
    expect(reloaded.hour, 6);
    expect(reloaded.minute, 30);
    expect(reloaded.label, '6:30 ص');
  });

  test('التفعيل يُحفظ منفصلًا عن الوقت', () async {
    final settings = ReminderSettings();
    await settings.setTime(hour: 21, minute: 15);
    await settings.setEnabled(true);

    final reloaded = ReminderSettings();
    await reloaded.load();
    expect(reloaded.enabled, isTrue);
    expect(reloaded.label, '9:15 م');
  });

  test('منتصف الليل والظهر يُعرضان ١٢ لا ٠', () {
    expect(ReminderSettings(hour: 0, minute: 5).label, '12:05 ص');
    expect(ReminderSettings(hour: 12, minute: 0).label, '12:00 م');
  });
}
