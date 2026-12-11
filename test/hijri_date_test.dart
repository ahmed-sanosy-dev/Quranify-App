// التاريخ الهجري: تقويم أم القرى، الأيام البيض، وأول موعد قادم.
// المرجع: تواريخ معلومة (١ رمضان ١٤٤٧ = ١٨ فبراير ٢٠٢٦، و١ شوال ١٤٤٧ =
// ٢٠ مارس ٢٠٢٦، و١ رمضان ١٤٤٥ = ١١ مارس ٢٠٢٤).
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/hijri_date.dart';

void main() {
  test('تحويل تواريخ مرجعية معروفة', () {
    // إعلان مصر: ١ رمضان ١٤٤٧ = ١٩ فبراير ٢٠٢٦ (مش ١٨ زي أم القرى).
    final ramadan1447 = HijriDate.fromGregorian(DateTime(2026, 2, 19));
    expect(ramadan1447.year, 1447);
    expect(ramadan1447.month, 9);
    expect(ramadan1447.day, 1);
    final dayBeforeRamadan = HijriDate.fromGregorian(DateTime(2026, 2, 18));
    expect(dayBeforeRamadan.month, 8);
    expect(dayBeforeRamadan.day, 30);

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

  // فرق حقيقي بين أم القرى وإعلان مصر: رمضان ١٤٤٧.
  test('الشهور اللي أعلنتها مصر بتغلب أم القرى (رمضان ١٤٤٧)', () {
    expect(HijriDate.fromGregorian(DateTime(2026, 2, 18)).day, 30);
    expect(HijriDate.fromGregorian(DateTime(2026, 2, 18)).month, 8);
    expect(HijriDate.fromGregorian(DateTime(2026, 2, 19)).month, 9);
    expect(HijriDate.fromGregorian(DateTime(2026, 2, 19)).day, 1);
    // شوال ١٤٤٧ = ٢٠ مارس ٢٠٢٦ (مطابق لأم القرى).
    expect(HijriDate.fromGregorian(DateTime(2026, 3, 20)).month, 10);
    expect(HijriDate.fromGregorian(DateTime(2026, 3, 20)).day, 1);
    // رمضان ٢٩ يوم: ١٩ مارس آخر رمضان.
    final lastRamadan = HijriDate.fromGregorian(DateTime(2026, 3, 19));
    expect(lastRamadan.month, 9);
    expect(lastRamadan.day, 29);
  });

  test('الشهور المعلنة متسقة: مفيش شهر أقل من ٢٩ ولا أكتر من ٣٠', () {
    final entries = HijriDate.egyptOverrides;
    for (var i = 0; i < entries.length; i++) {
      final start = DateTime.parse(entries[i].start);
      final nextStart = i + 1 < entries.length
          ? DateTime.parse(entries[i + 1].start)
          : null;
      if (nextStart == null) continue;
      final expectedMonth =
          entries[i].month == 12 ? 1 : entries[i].month + 1;
      final nextIsConsecutiveMonth = entries[i + 1].month == expectedMonth;
      // الفجوات مسموحة: الشهور اللي مصر وافقت فيها أم القرى مش مسجّلة،
      // والتحويل بيرجع لأم القرى فيها. بنتحقق من الطول للسطور المتجاورة بس.
      if (!nextIsConsecutiveMonth) continue;
      final length = nextStart.difference(start).inDays;
      expect(length, inInclusiveRange(29, 30),
          reason: '${entries[i].year}-${entries[i].month} طوله $length يوم');
    }
  });

  test('المناسبات على إعلان مصر: عاشوراء ورمضان ١٤٤٧/١٤٤٨', () {
    // ١ رمضان ١٤٤٨ = ٨ فبراير ٢٠٢٧ (أم القرى؛ مصر هتعلنه في وقته).
    expect(HijriDate.fromGregorian(DateTime(2027, 2, 8)).month, 9);
    expect(HijriDate.fromGregorian(DateTime(2027, 2, 8)).day, 1);
    // ١٠ محرم ١٤٤٨: نحسبه من التحويل ونعيد التحويل عليه.
    final ashura = HijriDate.nextOccurrence(
      month: 1,
      day: 10,
      hour: 8,
      minute: 0,
      now: DateTime(2026, 6, 20),
    );
    expect(ashura, isNotNull);
    expect(HijriDate.fromGregorian(ashura!).month, 1);
    expect(HijriDate.fromGregorian(ashura).day, 10);
  });

  test('الشهور المعلنة متأكدة والمستقبلية تقديرية', () {
    expect(HijriDate.fromGregorian(DateTime(2026, 2, 19)).confirmed, isTrue,
        reason: 'رمضان ١٤٤٧ معلن من دار الإفتاء');
    expect(HijriDate.fromGregorian(DateTime(2026, 3, 20)).confirmed, isTrue);
    expect(HijriDate.fromGregorian(DateTime(2027, 2, 8)).confirmed, isFalse,
        reason: 'رمضان ١٤٤٨ لسه ما اتعلنش');
    expect(HijriDate.fromGregorian(DateTime(2027, 3, 9)).confirmed, isFalse);
    expect(HijriDate.fromGregorian(DateTime(2026, 12, 11)).confirmed, isTrue,
        reason: 'رجب ١٤٤٨ معلن من دار الإفتاء (١٠ ديسمبر) ومطابق لأم القرى');
    expect(HijriDate.fromGregorian(DateTime(2026, 12, 11)).day, 2);
    final unconfirmed = HijriDate.fromGregorian(DateTime(2027, 2, 8));
    expect(unconfirmed.sourceLabel, contains('تقديري'));
    expect(unconfirmed.sourceLabel, contains('دار الإفتاء'));
    final confirmed = HijriDate.fromGregorian(DateTime(2026, 2, 19));
    expect(confirmed.sourceLabel, '· إعلان دار الإفتاء');
  });
}
