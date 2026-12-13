// آية اليوم: الجدول الثابت في `lib/services/daily_verses.dart`، والنص من حزمة
// `quran`. الاختبارات هنا بتحرس الجدول نفسه: كل آية موجودة، مفيش تكرار، والنص
// قصير يناسب سطر الودجت، والاختيار بيتغيّر كل يوم ويغطّي الجدول كله.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran/quran.dart' as quran;
import 'package:quran_fi/services/daily_verses.dart';

void main() {
  test('كل (سورة:آية) في الجدول موجودة فعلًا في حزمة quran', () {
    for (final verse in DailyVerses.table) {
      expect(verse.surah, inInclusiveRange(1, 114));
      final count = quran.getVerseCount(verse.surah);
      expect(verse.ayah, inInclusiveRange(1, count),
          reason: 'السورة ${verse.surah} فيها $count آية بس');
      expect(quran.getVerse(verse.surah, verse.ayah).trim(), isNotEmpty);
    }
  });

  test('مفيش آية مكرّرة في الجدول', () {
    final seen = <String>{};
    for (final verse in DailyVerses.table) {
      final key = '${verse.surah}:${verse.ayah}';
      expect(seen.add(key), isTrue, reason: '$key مكرّرة في الجدول');
    }
  });

  test('نص كل آية قصير يناسب سطر الودجت', () {
    for (final verse in DailyVerses.table) {
      final text = quran.getVerse(verse.surah, verse.ayah);
      expect(text.length, lessThan(96),
          reason: '${verse.surah}:${verse.ayah} طولها ${text.length}');
    }
  });

  test('رقم اليوم في السنة صح في أول السنة وآخرها', () {
    expect(DailyVerses.dayOfYear(DateTime(2026, 1, 1)), 1);
    expect(DailyVerses.dayOfYear(DateTime(2026, 12, 31)), 365);
    expect(DailyVerses.dayOfYear(DateTime(2028, 12, 31)), 366,
        reason: '٢٠٢٨ سنة كبيسة');
  });

  test('أول يوم في السنة أول آية في الجدول، ونفس اليوم نفس الآية', () {
    expect(DailyVerses.pickForDate(DateTime(2026, 1, 1)),
        DailyVerses.table.first);
    expect(DailyVerses.pickForDate(DateTime(2026, 3, 5)),
        DailyVerses.pickForDate(DateTime(2026, 3, 5)));
  });

  test('الآية بتتغيّر كل يوم، وكل آيات الجدول بتظهر خلال سنة', () {
    final start = DateTime.utc(2026, 1, 1);
    final seen = <String>{'${DailyVerses.table.first.surah}:'
        '${DailyVerses.table.first.ayah}'};
    var previous = DailyVerses.pickForDate(start);
    for (var day = 1; day < 365; day++) {
      final pick = DailyVerses.pickForDate(start.add(Duration(days: day)));
      final key = '${pick.surah}:${pick.ayah}';
      expect(key, isNot('${previous.surah}:${previous.ayah}'),
          reason: 'اليوم $day كرّر آية اليوم اللي قبله');
      seen.add(key);
      previous = pick;
    }
    expect(seen.length, DailyVerses.table.length,
        reason: 'كل آيات الجدول لازم تظهر خلال السنة');
  });
}
