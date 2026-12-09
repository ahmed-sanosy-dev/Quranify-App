import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_fi/services/api.dart';

void main() {
  group('FR-20 مهلة الشبكة وإعادة المحاولة المحدودة', () {
    test('خطأ 5xx يُعاد مرة واحدة ثم ينجح', () async {
      int calls = 0;
      final client = MockClient((request) async {
        calls++;
        if (calls == 1) return http.Response('boom', 503);
        return http.Response(
            '{"audio_file":{"audio_url":"https://example.test/a.mp3"}}', 200);
      });

      final url = await getRecitionUrl(7, 1, client: client);

      expect(calls, 2);
      expect(url, 'https://example.test/a.mp3');
    });

    test('خطأ 404 لا يُعاد', () async {
      int calls = 0;
      final client = MockClient((request) async {
        calls++;
        return http.Response('missing', 404);
      });

      await expectLater(
        getRecitionUrl(7, 1, client: client),
        throwsA(isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiErrorKind.notFound)),
      );
      expect(calls, 1);
    });

    test('فشل الشبكة المتكرر يتوقف بعد محاولتين', () async {
      int calls = 0;
      final client = MockClient((request) async {
        calls++;
        throw http.ClientException('no route');
      });

      await expectLater(
        getSurahs(client: client),
        throwsA(isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiErrorKind.network)),
      );
      expect(calls, kNetworkAttempts);
    });

    test('رد غير صالح يُصنَّف خطأ تحليل', () async {
      final client = MockClient((request) async => http.Response('not json', 200));

      await expectLater(
        getSurahs(client: client),
        throwsA(isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiErrorKind.parse)),
      );
    });
  });
}
