// ٢١ ديسمبر ٢٠٢٦ — قرار المستخدم: تطبيق قرآن عربي يبدأ بالعربي، والاختيار
// العربي هو «المختصر في التفسير»، بيتنزّل عند الطلب ومش محزوم في الحزمة.
//
// الاختبار ده بيحرس تلات حاجات:
//  ١) العربي أول اختيار في القائمة (فالافتراضي عربي من غير ما المستخدم يختار).
//  ٢) النص بيتنزّل من نفس المزوّد اللي التطبيق بيستخدمه (spa5k/tafsir_api)،
//     والطلب بيتكرر صفر مرات بعد أول تنزيل (كاش).
//  ٣) الاختيار المحزوم لسه بيشتغل من غير شبكة.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quran_fi/services/translation_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('العربي أول اختيار في القائمة والافتراضي عربي', () async {
    final choices = await translationChoices();
    expect(choices.first.key, kDefaultTranslationKey);
    expect(choices.first.language, 'ar');
    expect(choices.first.isRtl, isTrue);
    expect(choices.map((m) => m.key), contains('english_saheeh'));

    // مفيش اختيار مخزّن → العربي.
    expect(await selectedTranslationKey(), kDefaultTranslationKey);
  });

  test('الاختيار المخزّن بيتحترم', () async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{'translationKey': 'english_saheeh'},
    );
    expect(await selectedTranslationKey(), 'english_saheeh');
  });

  test('العربي بيتنزّل من المزوّد ويتخزّن، والطلب التاني من الكاش', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      expect(
        request.url.toString(),
        TranslationSource.url(1, 7),
      );
      return http.Response.bytes(
        utf8.encode(jsonEncode(<String, Object>{
          'text': 'طريق الذين أنعمت عليهم.',
          'ayah': 7,
          'surah': 1,
        })),
        200,
      );
    });

    final source = TranslationSource(client: client);
    final first = await source.verse(kDefaultTranslationKey, 1, 7);
    expect(first?.text, 'طريق الذين أنعمت عليهم.');
    expect(first?.footnotes, isNull);

    final second = await source.verse(kDefaultTranslationKey, 1, 7);
    expect(second?.text, first?.text);
    expect(calls, 1, reason: 'التنزيل بيحصل مرة واحدة، بعدها كاش');
  });

  test('شبكة واقعة من غير كاش → null (الصورة بتكمل بالآية لوحدها)', () async {
    final client = MockClient((_) async => http.Response('', 503));
    final source = TranslationSource(client: client);
    expect(await source.verse(kDefaultTranslationKey, 2, 255), isNull);
  });

  test('الرابط على المزوّد اللي التطبيق بيستخدمه أصلًا', () {
    expect(
      TranslationSource.url(59, 23),
      'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/'
      'ar-tafsir-al-mukhtasar/59/23.json',
    );
  });

  test('الاختيار المحزوم لسه بيقرا من الحزمة بلا شبكة', () async {
    final client = MockClient((_) async {
      fail('المحزوم مش المفروض يلمس الشبكة');
    });
    final source = TranslationSource(client: client);
    final verse = await source.verse('english_saheeh', 1, 7);
    expect(verse, isNotNull);
    expect(verse!.text, isNotEmpty);
  });

  test('السورة كلها في طلب واحد (مش طلب لكل آية)', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      expect(request.url.toString(), TranslationSource.surahUrl(1));
      return http.Response.bytes(
        utf8.encode(jsonEncode(<Map<String, Object>>[
          <String, Object>{'text': 'الأول', 'ayah': 1, 'surah': 1},
          <String, Object>{'text': 'الثاني', 'ayah': 2, 'surah': 1},
        ])),
        200,
      );
    });
    final source = TranslationSource(client: client);
    final all = await source.surahTexts(1);
    expect(all?.keys.toList(), <int>[1, 2]);
    expect(all?[2]?.text, 'الثاني');
    // نسخة جديدة من الخدمة = فتح السورة تاني بعد ما التطبيق اتقفل: لازم
    // تقرا من التخزين على الجهاز، مش تنزّل تاني.
    final again = await TranslationSource(client: client).surahTexts(1);
    expect(again?[1]?.text, 'الأول');
    expect(calls, 1, reason: 'السورة بتتنزّل مرة واحدة وتتخزّن على الجهاز');
  });
}
