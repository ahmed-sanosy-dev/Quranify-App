// توقيتات كلمات الآية: الخادم بيبعت لكل آية قائمة segments لكل كلمة، وفيها
// عناصر ناقصة زي [1] و[2] (كلمة بلا وقت). من غير ما تتفصل، كل الكلمات اللي
// بعدها بتتلخبط والعلامة بتبقى على كلمة غلط.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/word_timings.dart';

void main() {
  // مقتطف حقيقي من رد qdc للقارئ ٧ (مشاري العفاسي)، سورة الفاتحة.
  const payload = '''
{"audio_files":[{"chapter_id":1,"duration":46000,"verse_timings":[
 {"verse_key":"1:1","timestamp_from":0,"timestamp_to":6090,
  "segments":[[1,0,580],[2,580,1409],[3,1409,2502],[4,2502,5840]]},
 {"verse_key":"1:2","timestamp_from":6090,"timestamp_to":11680,
  "segments":[[1,6025,7025],[2,7025,7885],[3,7885,8515],[4,8515,11550]]},
 {"verse_key":"1:3","timestamp_from":11680,"timestamp_to":16300,
  "segments":[[1,11615,12855],[1],[2,12855,16180],[2],[1]]}
]}]}
''';

  test('التوقيتات بقت بالنسبة لصوت الآية نفسها', () {
    final chapter = parseChapterWordTimings(payload);
    final first = chapter['1:1']!;
    expect(first, hasLength(4));
    expect(first.first.word, 1);
    expect(first.first.startMs, 0);
    expect(first.first.endMs, 580);

    // الآية التانية بتبدأ عند ٦٠٩٠ في السورة، وأول مقطع فيها مسجّل عند
    // ٦٠٢٥ (قبل الحد بـ٦٥ms) — بيتقصّ على صفر مش بيتشال.
    final second = chapter['1:2']!;
    expect(second.first.word, 1);
    expect(second.first.startMs, 0);
    expect(second.first.endMs, 935);
  });

  test('العناصر الناقصة بتتخطى والكلمات الصح بتفضل', () {
    final third = parseChapterWordTimings(payload)['1:3']!;
    expect(third.map((t) => t.word), <int>[1, 2]);
    expect(third.first.startMs, 0);
  });

  test('رد مش مفهوم أو فاضي بيرجّع مفيش توقيتات', () {
    expect(parseChapterWordTimings('not json'), isEmpty);
    expect(parseChapterWordTimings('{}'), isEmpty);
    expect(parseChapterWordTimings('{"audio_files":[]}'), isEmpty);
    expect(parseChapterWordTimings('{"audio_files":[{"verse_timings":[]}]}'),
        isEmpty);
  });

  test('الموضع بيتحول لرقم الكلمة الصح', () {
    const timings = <VerseWordTiming>[
      VerseWordTiming(word: 1, startMs: 0, endMs: 500),
      VerseWordTiming(word: 2, startMs: 500, endMs: 1200),
      VerseWordTiming(word: 3, startMs: 1200, endMs: 2000),
    ];
    expect(wordAtPosition(timings, const Duration(milliseconds: 100)), 1);
    expect(wordAtPosition(timings, const Duration(milliseconds: 500)), 2);
    expect(wordAtPosition(timings, const Duration(milliseconds: 1999)), 3);
    // سكتة في الآخر: العلامة بتفضل على آخر كلمة مش بتطفي.
    expect(wordAtPosition(timings, const Duration(milliseconds: 5000)), 3);
    expect(
        wordAtPosition(
            const <VerseWordTiming>[], const Duration(milliseconds: 10)),
        isNull);
  });

  test('سورة أو قارئ برّه النطاق ما بيبعتش طلب', () async {
    expect(
        await fetchVerseWordTimings(reciterId: 7, surah: 0, ayah: 1), isEmpty);
    expect(
        await fetchVerseWordTimings(reciterId: 0, surah: 1, ayah: 1), isEmpty);
  });
}
