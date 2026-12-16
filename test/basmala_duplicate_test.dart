// البسملة ما تتكررش: النص اللي التطبيق بيشيله بيفصل بسملة مطلع السورة عن أول
// آية ويحطها سطر لوحدها. لو آية ١ كانت لسه فيها البسملة (أو سطر البسملة
// اتحط لسورة مالها بسملة) هتتطبع مرتين — المصمم شاف ده في الرحمن من رد API،
// وإحنا بنقرا تنزيل، فالاختبار ده بيقفل الباب من عندنا.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/quran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
  });

  test('آية ١ مابتبدأش بالبسملة إلا الفاتحة (بسملتها آية)', () {
    final offenders = <int>[];
    for (final surah in mushaf.surahs) {
      final first = mushaf.verse(surah.index, 1);
      if (first == null) continue;
      final words = first.uthmani.split(' ').take(4).toList();
      final startsWithBasmala = words.length == 4 &&
          words[0].startsWith('بِسْمِ') &&
          words[1].startsWith('ٱللَّهِ');
      if (startsWithBasmala && surah.index != 1) offenders.add(surah.index);
    }
    expect(offenders, isEmpty,
        reason: 'السور دي هتطبع البسملة مرتين لو الشاشة حطّت سطرها');
  });

  test('سطر البسملة موجود للسور اللي ليها بسملة بس', () {
    final withBasmala = mushaf.surahs
        .where((surah) => surah.hasBasmala)
        .map((surah) => surah.index)
        .toSet();
    final expected = <int>{
      for (final surah in mushaf.surahs)
        if (!QuranRepository.surahsWithoutBasmala.contains(surah.index))
          surah.index,
    };
    expect(withBasmala, expected,
        reason: 'الفاتحة (بسملتها آية) والتوبة (مالهاش بسملة) بره المجموعة');
  });

  test('بسملة السورة + آية ١ = النص الأصلي بلا نقص', () {
    // ٢٧:٣٠ فيها البسملة جوه الآية (سليمان) — التأكد إننا ما شلناهاش.
    final verse = mushaf.verse(27, 30)!;
    expect(verse.uthmani.contains('بِسْمِ'), isTrue);
  });
}
