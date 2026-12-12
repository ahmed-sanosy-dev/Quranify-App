// قناة التذكيرات والأخطاء المبلوعة (أحمد، ١٧ ديسمبر ٢٠٢٦).
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/notifications/notification_gateway_io.dart';

void main() {
  test('قناة التذكيرات معرّف جديد وأهمية عالية', () {
    final android = reminderNotificationDetails().android!;

    expect(android.channelId, 'reminder');
    expect(android.importance, Importance.high,
        reason: 'default بتستقر في الدرج من غير بانر');
    expect(android.priority, Priority.high);
    expect(android.sound, isA<RawResourceAndroidNotificationSound>());
    expect((android.sound! as RawResourceAndroidNotificationSound).sound,
        'tone_soft',
        reason: 'صوت التطبيق الهادي، مش صوت النظام الافتراضي');
    expect(android.channelId, isNot(LocalNotificationGateway.channelId),
        reason:
            'أندرويد بيتجاهل تغيير أهمية قناة موجودة، فالمعرّف لازم يبقى جديد');
  });

  group('الجدولة ما بتتبلعش', () {
    test('دقيق فشل وغير دقيق نجح ⇒ مفيش خطأ للمستخدم', () async {
      final modes = <AndroidScheduleMode>[];
      final error = await attemptSchedule(
        mode: AndroidScheduleMode.exactAllowWhileIdle,
        schedule: (mode) async {
          modes.add(mode);
          if (mode == AndroidScheduleMode.exactAllowWhileIdle) {
            throw Exception('exact rejected');
          }
        },
      );

      expect(error, isNull);
      expect(modes, <AndroidScheduleMode>[
        AndroidScheduleMode.exactAllowWhileIdle,
        AndroidScheduleMode.inexactAllowWhileIdle,
      ]);
    });

    test('الاتنين فشلوا ⇒ الخطأ بيترجع مش بيتبلع', () async {
      final error = await attemptSchedule(
        mode: AndroidScheduleMode.exactAllowWhileIdle,
        schedule: (mode) async => throw Exception('boom:$mode'),
      );

      expect(error, isNotNull);
    });

    test('غير دقيق فشل ⇒ الخطأ بيترجع', () async {
      final error = await attemptSchedule(
        mode: AndroidScheduleMode.inexactAllowWhileIdle,
        schedule: (_) async => throw Exception('boom'),
      );

      expect(error, isNotNull);
    });

    test('نجحت ⇒ مفيش خطأ', () async {
      expect(
        await attemptSchedule(
          mode: AndroidScheduleMode.inexactAllowWhileIdle,
          schedule: (_) async {},
        ),
        isNull,
      );
    });
  });
}
