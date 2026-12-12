import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_fi/services/mp3quran_source.dart';
import 'package:quran_fi/services/tilawa_source.dart';

/// مصدر الاستماع بقيمة معروفة: العفاسي (٧) بيسمع من quranicaudio، مش من
/// mp3quran. الرابط هنا هو نفس شكل اللي `getRecitionUrl` بترجّعه.
class _FakeTilawa implements TilawaSource {
  _FakeTilawa({this.empty = false});

  final bool empty;
  final List<String> calls = <String>[];

  @override
  Future<String> urlFor({
    required int reciterId,
    required int surahNumber,
  }) async {
    calls.add('$reciterId:$surahNumber');
    if (empty) return '';
    final padded = surahNumber.toString().padLeft(3, '0');
    return 'https://download.quranicaudio.com/qdc/mishari_al_afasy/'
        'murattal/$padded.mp3';
  }
}

const _recitersJson = '''
{"reciters":[{"id":7,"name":"أحمد سعود","moshaf":[{"id":1,"name":"حفص","server":"https://cdn.mp3quran.net/audio/ahmad-saud/r1/","surah_total":114}]}]}
''';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('tarteel-download-identity');
  });

  tearDown(() async {
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  /// نفس توصيل `service_locator.dart`: التنزيل بياخد رابطه من مصدر الاستماع.
  Mp3QuranSource build({
    required TilawaSource tilawa,
    required Future<http.StreamedResponse> Function(http.BaseRequest) handler,
  }) =>
      Mp3QuranSource(
        client: MockClient.streaming((request, bodyStream) async {
          return handler(request);
        }),
        directory: () async => temp,
        urlResolver: (reciterId, surahId) => tilawa.urlFor(
          reciterId: reciterId,
          surahNumber: surahId,
        ),
      );

  test('التنزيل بيطلب نفس رابط الاستماع بالحرف (نفس host ونفس path)', () async {
    final tilawa = _FakeTilawa();
    final requested = <Uri>[];
    final source = build(
      tilawa: tilawa,
      handler: (request) async {
        requested.add(request.url);
        return http.StreamedResponse(
          Stream.value(List<int>.filled(64, 3)),
          200,
          contentLength: 64,
        );
      },
    );

    await source.start(surahId: 1, reciterId: 7).toList();

    // الرابط المتوقّع من مصدر الاستماع نفسه (نسخة تانية عشان ما نزوّدش
    // عدّاد النداءات على النسخة اللي التنزيل استخدمها).
    final expected = await _FakeTilawa().urlFor(reciterId: 7, surahNumber: 1);
    final expectedUri = Uri.parse(expected);
    expect(tilawa.calls, ['7:1']);
    expect(requested, hasLength(1), reason: 'طلب شبكة واحد بس: ملف السورة');
    expect(requested.single.host, expectedUri.host);
    expect(requested.single.path, expectedUri.path);
    expect(requested.single.toString(), expected);
    expect(source.lastUrl, expected);
    // مش خادم mp3quran اللي كان بيطلع «أحمد سعود» بدل العفاسي.
    expect(requested.single.host, isNot('cdn.mp3quran.net'));
  });

  test('ما بيقرأش فهرس قراء mp3quran لما الاستماع يدّي رابط', () async {
    final tilawa = _FakeTilawa();
    final source = build(
      tilawa: tilawa,
      handler: (request) async {
        if (request.url.toString() == Mp3QuranSource.recitersEndpoint) {
          fail('التنزيل قرأ فهرس mp3quran بدل رابط الاستماع');
        }
        return http.StreamedResponse(
          Stream.value(List<int>.filled(16, 9)),
          200,
          contentLength: 16,
        );
      },
    );

    final progress = await source.start(surahId: 112, reciterId: 7).toList();
    expect(progress.last.done, isTrue);
  });

  test('الاستئناف شغال على رابط الاستماع الجديد (Range + 206)', () async {
    final tilawa = _FakeTilawa();
    final bytes = List<int>.generate(5000, (i) => i % 251);
    // جزء نازل قبل كده في مسار التنزيل الحالي (audio_v2).
    final probe = Mp3QuranSource(directory: () async => temp);
    final file = await probe.fileFor(1, 7);
    await file.writeAsBytes(bytes.sublist(0, 2000));

    String? rangeHeader;
    final source = build(
      tilawa: tilawa,
      handler: (request) async {
        rangeHeader = request.headers['range'] ?? request.headers['Range'];
        return http.StreamedResponse(
          Stream.value(bytes.sublist(2000)),
          206,
          contentLength: bytes.length - 2000,
          headers: {'content-range': 'bytes 2000-4999/${bytes.length}'},
        );
      },
    );

    final progress = await source.start(surahId: 1, reciterId: 7).toList();
    expect(rangeHeader, 'bytes=2000-');
    expect(progress.first.receivedBytes, 2000);
    expect(progress.last.done, isTrue);
    expect(await file.readAsBytes(), bytes);
  });

  test('لو الاستماع رجّع رابط فاضي، بنرجع لمصدر mp3quran', () async {
    final tilawa = _FakeTilawa(empty: true);
    final requested = <Uri>[];
    final source = build(
      tilawa: tilawa,
      handler: (request) async {
        requested.add(request.url);
        if (request.url.toString() == Mp3QuranSource.recitersEndpoint) {
          return http.StreamedResponse(
            Stream.value(utf8.encode(_recitersJson)),
            200,
          );
        }
        return http.StreamedResponse(
          Stream.value(List<int>.filled(32, 1)),
          200,
          contentLength: 32,
        );
      },
    );

    await source.start(surahId: 1, reciterId: 7).toList();
    expect(requested.map((u) => u.toString()), [
      Mp3QuranSource.recitersEndpoint,
      'https://cdn.mp3quran.net/audio/ahmad-saud/r1/001.mp3',
    ]);
  });
}
