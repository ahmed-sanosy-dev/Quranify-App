// سياسة جدولة تذكير الورد (FR-31): الموعد التالي وكتم التذكير أثناء الإنصات.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/reminder_schedule.dart';

void main() {
  test('قبل الموعد النهاردة يرجع النهاردة', () {
    final now = DateTime(2026, 12, 10, 19, 30);
    final next = ReminderSchedule.nextOccurrence(hour: 20, minute: 0, now: now);
    expect(next, DateTime(2026, 12, 10, 20, 0));
    expect(ReminderSchedule.delayUntilNext(hour: 20, minute: 0, now: now),
        const Duration(minutes: 30));
  });

  test('بعد الموعد يرجع بكرة', () {
    final now = DateTime(2026, 12, 10, 20, 1);
    expect(ReminderSchedule.nextOccurrence(hour: 20, minute: 0, now: now),
        DateTime(2026, 12, 11, 20, 0));
  });

  test('الموعد بالثانية نفسها يروح لبكرة لا للنهاردة', () {
    final now = DateTime(2026, 12, 10, 20, 0);
    expect(ReminderSchedule.nextOccurrence(hour: 20, minute: 0, now: now),
        DateTime(2026, 12, 11, 20, 0));
  });

  test('آخر يوم في الشهر ينتقل للشهر التالي', () {
    final now = DateTime(2026, 12, 31, 21, 0);
    expect(ReminderSchedule.nextOccurrence(hour: 20, minute: 0, now: now),
        DateTime(2027, 1, 1, 20, 0));
  });

  test('التذكير يُكتم أثناء الإنصات فقط', () {
    expect(ReminderSchedule.shouldSuppress(isListening: true), isTrue);
    expect(ReminderSchedule.shouldSuppress(isListening: false), isFalse);
  });
}
