// التاريخ الهجري: تحويل جدولي، الأيام البيض، وأول موعد قادم.
// المرجع: تواريخ معلومة (١ رمضان ١٤٤٧ = ١٨ فبراير ٢٠٢٦، و١ شوال ١٤٤٧ =
// ٢٠ مارس ٢٠٢٦، و١ رمضان ١٤٤٥ = ١١ مارس ٢٠٢٤).
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/hijri_date.dart';

void main() {
  test('تحويل تواريخ مرجعية معروفة', () {
    final ramadan1447 = HijriDate.fromGregorian(DateTime(2026, 2, 18));
    expect(ramadan1447.year, 1447);
    expect(ramadan1447.month, 9);
    expect(ramadan1447.day, 1);

    final eid1447 = HijriDate.fromGregorian(DateTime(2026, 3, 20));
    expect(eid1447.month, 10);
    expect(eid1447.day, 1);

    final ramadan1445 = HijriDate.fromGregorian(DateTime(2024, 3, 11));
    expect(ramadan1445.year, 1445);
    expect(ramadan1445.month, 9);
    expect(ramadan1445.day, 1);
  });

  test('الشهور والأرقام العربية', () {
    final date = HijriDate.fromGregorian(DateTime(2026, 12, 10));
    expect(date.monthName, HijriDate.monthNames[date.month - 1]);
    expect(date.label, contains('هـ'));
    expect(date.label, isNot(contains(RegExp(r'[0-9]'))));
    expect(HijriDate.toArabicDigits(1448), '١٤٤٨');
    expect(HijriDate.toArabicDigits(0), '٠');
  });

  test('الأيام البيض ١٣ و١٤ و١٥', () {
    expect(const HijriDate(year: 1448, month: 7, day: 12).isWhiteDay, isFalse);
    expect(const HijriDate(year: 1448, month: 7, day: 13).isWhiteDay, isTrue);
    expect(const HijriDate(year: 1448, month: 7, day: 14).isWhiteDay, isTrue);
    expect(const HijriDate(year: 1448, month: 7, day: 15).isWhiteDay, isTrue);
    expect(const HijriDate(year: 1448, month: 7, day: 16).isWhiteDay, isFalse);
  });

  test('أول موعد قادم لرمضان بعد تاريخ معروف', () {
    final next = HijriDate.nextOccurrence(
      month: 9,
      day: 1,
      hour: 20,
      minute: 0,
      now: DateTime(2026, 12, 10, 12),
    );
    expect(next, isNotNull);
    final hijri = HijriDate.fromGregorian(next!);
    expect(hijri.month, 9);
    expect(hijri.day, 1);
    expect(next.isAfter(DateTime(2026, 12, 10, 12)), isTrue);
    expect(next.hour, 20);
  });

  test('أول يوم من الأيام البيض القادمة يومه الهجري ١٣', () {
    final start = HijriDate.nextWhiteDaysStart(
      hour: 21,
      minute: 0,
      now: DateTime(2026, 12, 10, 12),
    );
    expect(start, isNotNull);
    expect(HijriDate.fromGregorian(start!).day, 13);
    expect(start.isAfter(DateTime(2026, 12, 10, 12)), isTrue);
  });

  test('لو النهاردة ١٣ والوقت عدّى، الموعد يبقى الشهر الجاي', () {
    final now = DateTime(2026, 12, 10, 12);
    final hijri = HijriDate.fromGregorian(now);
    // نجرّب على أي يوم ١٣ هجري في المستقبل القريب.
    final thirteen = HijriDate.nextWhiteDaysStart(
      hour: 21,
      minute: 0,
      now: now,
    )!;
    expect(HijriDate.fromGregorian(thirteen).day, 13);
    // نفس اليوم لكن بعد الموعد بساعة: لازم يبعد شهرًا تقريبًا.
    final later = HijriDate.nextWhiteDaysStart(
      hour: 21,
      minute: 0,
      now: DateTime(thirteen.year, thirteen.month, thirteen.day, 22),
    )!;
    expect(later.isAfter(DateTime(thirteen.year, thirteen.month, thirteen.day, 22)),
        isTrue);
    expect(HijriDate.fromGregorian(later).day, 13);
    expect(hijri.year, greaterThan(1400));
  });
}
