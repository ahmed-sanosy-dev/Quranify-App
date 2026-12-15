import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_fi/services/translation_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('وسوم الترجمة بتتشال والحواشي كمان', () {
    expect(
      stripTranslationMarkup(
          'In the name of Allāh,<sup foot_note=195932>1</sup> the Merciful.'),
      'In the name of Allāh, the Merciful.',
    );
    expect(stripTranslationMarkup('a   b\n c'), 'a b c');
    expect(stripTranslationMarkup('&amp; &quot;x&quot;'), '& "x"');
  });

  test('بتجيب ترجمة السورة وبتخزنها، والتاني بيقرا من التخزين', () async {
    var requests = 0;
    final client = MockClient((request) async {
      requests++;
      expect(request.url.toString(),
          contains('/quran/translations/20?chapter_number=1'));
      return http.Response(
        jsonEncode(<String, Object>{
          'translations': <Object>[
            <String, Object>{
              'resource_id': 20,
              'text': 'One<sup foot_note=9>1</sup>'
            },
            <String, Object>{'resource_id': 20, 'text': 'Two'},
          ],
        }),
        200,
      );
    });
    final repo = TranslationRepository(client: client);

    final first = await repo.chapter(translationId: 20, surah: 1);
    expect(first, <String>['One', 'Two']);
    expect(requests, 1);

    final second = await repo.chapter(translationId: 20, surah: 1);
    expect(second, <String>['One', 'Two']);
    expect(requests, 1, reason: 'التاني بيتقرا من التخزين مش من الشبكة');

    await repo.clearCache(20, 1);
    await repo.chapter(translationId: 20, surah: 1);
    expect(requests, 2, reason: 'بعد المسح بيرجع للشبكة');
  });

  test('رد مش 200 بيرمي خطأ واضح', () async {
    final repo = TranslationRepository(
      client: MockClient((_) async => http.Response('nope', 500)),
    );
    expect(
      () => repo.chapter(translationId: 20, surah: 1),
      throwsA(isA<Exception>()),
    );
  });
}
