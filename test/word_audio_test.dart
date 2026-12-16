// كلمات الآية وصوتها (وضع كلمة-كلمة): الخادم بيرجّع علامة نهاية الآية مع
// الكلمات، ولازم تتفصل. من غير الفصل ده بيبقى فيه كلمة زيادة في العدّ
// والتعليم بيقف على آخر كلمة غلط.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/word_audio.dart';

void main() {
  const payload = '''
{"verse":{"id":1,"verse_key":"1:1","words":[
 {"id":1,"position":1,"audio_url":"wbw/001_001_001.mp3","char_type_name":"word","text_uthmani":"بِسْمِ"},
 {"id":2,"position":2,"audio_url":"wbw/001_001_002.mp3","char_type_name":"word","text_uthmani":"ٱللَّهِ"},
 {"id":3,"position":3,"audio_url":null,"char_type_name":"end","text_uthmani":"١"}
]}}
''';

  test('بيفصل الكلمات عن علامة نهاية الآية ويبني رابط الصوت', () {
    final words = parseAyahWords(payload);
    expect(words, hasLength(2));
    expect(words.first.position, 1);
    expect(words.first.text, 'بِسْمِ');
    expect(words.first.uri.toString(),
        'https://verses.quran.com/wbw/001_001_001.mp3');
    expect(words.last.position, 2);
  });

  test('رد مش مفهوم أو ناقص بيرجّع قائمة فاضية', () {
    expect(parseAyahWords('not json'), isEmpty);
    expect(parseAyahWords('{"verse":{"words":[]}}'), isEmpty);
    expect(parseAyahWords('{}'), isEmpty);
  });

  test('كلمة بلا صوت بتتخطى بدل ما توقف التشغيل', () {
    const body = '''
{"verse":{"words":[
 {"position":1,"audio_url":"wbw/a.mp3","char_type_name":"word","text_uthmani":"أ"},
 {"position":2,"audio_url":null,"char_type_name":"word","text_uthmani":"ب"},
 {"position":3,"audio_url":"wbw/c.mp3","char_type_name":"word","text_uthmani":"ج"}
]}}
''';
    final words = parseAyahWords(body);
    expect(words.map((word) => word.position), <int>[1, 3]);
  });

  test('سورة أو آية برّه النطاق ما بتبعتش طلب', () async {
    expect(await fetchAyahWords(surah: 0, ayah: 1), isEmpty);
    expect(await fetchAyahWords(surah: 115, ayah: 1), isEmpty);
    expect(await fetchAyahWords(surah: 1, ayah: 0), isEmpty);
  });
}
