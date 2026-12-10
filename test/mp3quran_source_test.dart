import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/mp3quran_source.dart';

const _recitersJson = '''
{"reciters":[{"id":163,"name":"حاتم واعر","moshaf":[{"id":1,"name":"حفص","server":"https://cdn.mp3quran.net/audio/hatem-waer/r1/","surah_total":114}]}]}
''';

void main() {
  late Directory temp;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('tarteel-mp3quran-test');
  });

  tearDown(() async {
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  Mp3QuranSource build(Future<http.StreamedResponse> Function(http.BaseRequest) handler) =>
      Mp3QuranSource(
        client: MockClient.streaming((request, bodyStream) async {
          return handler(request);
        }),
        directory: () async => temp,
      );

  test('يبني رابط الملف برقم سورة من ثلاثة أرقام', () {
    expect(
      Mp3QuranSource.urlFor('https://cdn.mp3quran.net/audio/x/r1/', 1),
      'https://cdn.mp3quran.net/audio/x/r1/001.mp3',
    );
    expect(
      Mp3QuranSource.urlFor('https://cdn.mp3quran.net/audio/x/r1', 112),
      'https://cdn.mp3quran.net/audio/x/r1/112.mp3',
    );
  });

  test('يقرأ خادم القارئ من فهرس mp3quran', () async {
    final source = build((request) async {
      expect(request.url.toString(), Mp3QuranSource.recitersEndpoint);
      return http.StreamedResponse(
        Stream.value(utf8.encode(_recitersJson)),
        200,
      );
    });
    expect(await source.serverFor(163),
        'https://cdn.mp3quran.net/audio/hatem-waer/r1/');
  });

  test('يرجع للخادم الاحتياطي لو فشل الفهرس', () async {
    final source = build((request) async {
      return http.StreamedResponse(const Stream.empty(), 503);
    });
    expect(await source.serverFor(163), Mp3QuranSource.fallbackServer);
  });

  test('ينزّل الملف ويكمل التقدم بنفس حجم البايتات', () async {
    final bytes = List<int>.generate(4000, (i) => i % 256);
    final source = build((request) async {
      if (request.url.path.endsWith('reciters')) {
        return http.StreamedResponse(
            Stream.value(utf8.encode(_recitersJson)), 200);
      }
      expect(request.url.toString(),
          'https://cdn.mp3quran.net/audio/hatem-waer/r1/112.mp3');
      return http.StreamedResponse(
        Stream.fromIterable([
          bytes.sublist(0, 1000),
          bytes.sublist(1000, 3000),
          bytes.sublist(3000),
        ]),
        200,
        contentLength: bytes.length,
      );
    });

    final progress = await source.start(surahId: 112, reciterId: 163).toList();
    expect(progress.first.receivedBytes, 0);
    expect(progress.first.totalBytes, 4000);
    expect(progress.last.done, isTrue);
    expect(progress.last.receivedBytes, 4000);
    final file = await source.fileFor(112, 163);
    expect(await file.readAsBytes(), bytes);
  });

  test('يرمي DownloadUnavailable على رد غير ناجح', () async {
    final source = build((request) async {
      if (request.url.path.endsWith('reciters')) {
        return http.StreamedResponse(
            Stream.value(utf8.encode(_recitersJson)), 200);
      }
      return http.StreamedResponse(const Stream.empty(), 404);
    });
    await expectLater(
      source.start(surahId: 112, reciterId: 163).toList(),
      throwsA(isA<DownloadUnavailable>()),
    );
  });

  test('الإلغاء يوقف التنزيل ويحذف الملف الناقص', () async {
    final controller = StreamController<List<int>>();
    final source = build((request) async {
      if (request.url.path.endsWith('reciters')) {
        return http.StreamedResponse(
            Stream.value(utf8.encode(_recitersJson)), 200);
      }
      return http.StreamedResponse(controller.stream, 200, contentLength: 9000);
    });

    final events = <DownloadProgress>[];
    final done = source
        .start(surahId: 112, reciterId: 163)
        .forEach(events.add);
    controller.add(List<int>.filled(1000, 7));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await source.cancel(surahId: 112, reciterId: 163);
    controller.add(List<int>.filled(1000, 7));
    await controller.close();
    await done;

    expect(events.last.done, isFalse);
    final file = await source.fileFor(112, 163);
    expect(await file.exists(), isFalse);
  });
}
