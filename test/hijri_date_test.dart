// التاريخ الهجري: تقويم أم القرى، الأيام البيض، وأول موعد قادم.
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

  // عيب R4-١: التطبيق كان متأخر يومًا عن إعلان مصر.
  test('مطابق لإعلان مصر: ١٠ ديسمبر ٢٠٢٦ = ١ رجب، و١١ ديسمبر = ٢ رجب', () {
    final first = HijriDate.fromGregorian(DateTime(2026, 12, 10));
    expect(first.year, 1448);
    expect(first.month, 7);
    expect(first.day, 1);
    expect(first.monthName, 'رجب');

    final second = HijriDate.fromGregorian(DateTime(2026, 12, 11));
    expect(second.year, 1448);
    expect(second.month, 7);
    expect(second.day, 2);
    expect(second.label, '٢ رجب ١٤٤٨ هـ');
  });

  // عيب R4-٢: الأيام البيض كانت بتتحسب على التاريخ المتأخر.
  test('الأيام البيض في رجب ١٤٤٨ = ٢٢ و٢٣ و٢٤ ديسمبر ٢٠٢٦', () {
    final start = HijriDate.nextWhiteDaysStart(
      hour: 9,
      minute: 0,
      now: DateTime(2026, 12, 11, 12),
    );
    expect(start, isNotNull);
    expect(start, DateTime(2026, 12, 22, 9, 0));
    expect(HijriDate.fromGregorian(start!).day, 13);
    expect(HijriDate.fromGregorian(DateTime(2026, 12, 23)).day, 14);
    expect(HijriDate.fromGregorian(DateTime(2026, 12, 24)).day, 15);
    expect(HijriDate.fromGregorian(DateTime(2026, 12, 25)).day, 16);
  });

  test('التحويل شغال برة مدى أم القرى كمان (مش بيرمي)', () {
    final old = HijriDate.fromGregorian(DateTime(1930, 1, 1));
    expect(old.year, greaterThan(1300));
    expect(old.month, inInclusiveRange(1, 12));
    expect(old.day, inInclusiveRange(1, 30));
  });

  // مرجع خارجي: ١ رمضان = ٨ فبراير ٢٠٢٧. سنة أم القرى لهذا اليوم ١٤٤٨
  // (رمضان ١٤٤٩ يبدأ في ٢٠٢٨)، فالتاريخ صح والسنة اللي في المرجع كانت مكتوبة
  // ١٤٤٩ بالغلط.
  test('١ رمضان = ٨ فبراير ٢٠٢٧ (سنة أم القرى ١٤٤٨)', () {
    final ramadan = HijriDate.fromGregorian(DateTime(2027, 2, 8));
    expect(ramadan.year, 1448);
    expect(ramadan.month, 9);
    expect(ramadan.day, 1);
    final dayBefore = HijriDate.fromGregorian(DateTime(2027, 2, 7));
    expect(dayBefore.month, 8);
    expect(dayBefore.day, 30);
  });
}
