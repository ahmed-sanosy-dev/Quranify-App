// مصحف بالتفسير: التنزيل، التخزين المحلي، ورسالة «غير متاح» بلا إنترنت.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_fi/pages/tafsir_sheet.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/tafsir_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('بينزّل التفسير ويحفظه، والمرة التانية من غير شبكة', () async {
    var calls = 0;
    final client = MockClient((request) async {
      calls++;
      expect(request.url.path, contains('/ar-tafsir-muyassar/2/255.json'));
      return http.Response.bytes(
          utf8.encode('{"text":"تفسير آية الكرسي"}'), 200,
          headers: <String, String>{'content-type': 'application/json; charset=utf-8'});
    });
    final repo = TafsirRepository(client: client);
    expect(await repo.tafsirFor(2, 255), 'تفسير آية الكرسي');
    expect(await repo.tafsirFor(2, 255), 'تفسير آية الكرسي');
    expect(calls, 1, reason: 'المرة التانية من الكاش');
  });

  test('لو الشبكة وقعت بيرجع null', () async {
    final client = MockClient((request) async => http.Response('', 500));
    final repo = TafsirRepository(client: client);
    expect(await repo.tafsirFor(1, 1), isNull);
  });

  testWidgets('الورقة بتعرض التفسير، و«غير متاح» لو مفيش نص', (tester) async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/1/2.json')) {
        return http.Response.bytes(
            utf8.encode('{"text":"تفسير الآية الثانية"}'), 200,
            headers: <String, String>{
              'content-type': 'application/json; charset=utf-8'
            });
      }
      return http.Response('', 503);
    });
    final repo = TafsirRepository(client: client);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TafsirSheet(
          repository: repo,
          verses: const <QuranVerse>[
            QuranVerse(surah: 1, ayah: 1, uthmani: 'بسم الله', simple: 'بسم الله'),
            QuranVerse(surah: 1, ayah: 2, uthmani: 'الحمد لله', simple: 'الحمد لله'),
          ],
        ),
      ),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    expect(find.text('تفسير الآية الثانية'), findsOneWidget);
    expect(find.textContaining('التفسير غير متاح'), findsOneWidget);
    expect(find.text(TafsirRepository.attribution), findsOneWidget);
  });
}
