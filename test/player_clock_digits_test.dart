// نص زمن المشغّل بأرقام عربية-هندية.
//
// ١٦ ديسمبر ٢٠٢٦: `PlayerProgress.clockLabel` بيبني `'$minutes:$seconds'`
// بالإيد بلا `arabicDigits`، والنص ده بيتعرض في `Text` مباشرة تحت شريط التقدّم
// وفي سطر «س من ص». نفس عيب `_clock()` في `surahs_page` اللي الجولدن كشفه.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/player_shapes.dart';

void main() {
  test('نص الزمن عربي-هندي (دقايق:ثواني)', () {
    expect(PlayerProgress.clockLabel(const Duration(minutes: 3, seconds: 45)),
        '٣:٤٥');
    expect(PlayerProgress.clockLabel(const Duration(seconds: 7)), '٠:٠٧');
  });

  test('نص الزمن عربي-هندي (ساعات:دقايق:ثواني)', () {
    expect(
        PlayerProgress.clockLabel(
            const Duration(hours: 1, minutes: 2, seconds: 3)),
        '١:٠٢:٠٣');
  });

  test('مفيش رقم لاتيني في أي مخرج', () {
    for (final d in <Duration>[
      const Duration(seconds: 0),
      const Duration(minutes: 10, seconds: 5),
      const Duration(hours: 12, minutes: 30, seconds: 9),
    ]) {
      final label = PlayerProgress.clockLabel(d);
      expect(RegExp(r'[0-9]').hasMatch(label), isFalse,
          reason: 'رقم لاتيني في «$label»');
    }
  });
}
