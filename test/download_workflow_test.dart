// مسارات التنزيل الكاملة: طابور، إلغاء وإعادة، قطع النت، إغلاق التطبيق
// والتنزيل شغال، والتنزيل مع التلاوة والراديو في نفس الوقت.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/mp3quran_source.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _FakeSource implements DownloadSource {
  final List<int> started = <int>[];
  final List<int> cancelled = <int>[];
  final List<StreamController<DownloadProgress>> controllers =
      <StreamController<DownloadProgress>>[];

  @override
  Stream<DownloadProgress> start(
      {required int surahId, required int reciterId}) {
    started.add(surahId);
    final controller = StreamController<DownloadProgress>();
    controllers.add(controller);
    return controller.stream;
  }

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {
    cancelled.add(surahId);
  }
}

class _LocalSource implements LocalFileDownloadSource {
  _LocalSource();

  String? path;
  final List<int> started = <int>[];
  final List<StreamController<DownloadProgress>> controllers =
      <StreamController<DownloadProgress>>[];

  @override
  Stream<DownloadProgress> start(
      {required int surahId, required int reciterId}) {
    started.add(surahId);
    final controller = StreamController<DownloadProgress>();
    controllers.add(controller);
    return controller.stream;
  }

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {}

  @override
  Future<String?> localPathFor(
          {required int surahId, required int reciterId}) async =>
      path;

  @override
  String? cachedPathFor({required int surahId, required int reciterId}) => path;
}

void main() {
  late _FakeSource source;
  late DownloadManager manager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    source = _FakeSource();
    manager = DownloadManager(source: source, isSupported: true);
  });

  tearDown(() => manager.dispose());

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  test('تنزيل تانية والتانية بتستنى دورها وتبدأ لوحدها بعد الأولى', () async {
    await manager.enqueue(surahId: 1, reciterId: 7);
    await manager.enqueue(surahId: 2, reciterId: 7);

    expect(source.started, <int>[1]);
    expect(manager.tasks.map((t) => t.status),
        <DownloadStatus>[DownloadStatus.running, DownloadStatus.queued]);

    source.controllers[0].add(
        const DownloadProgress(receivedBytes: 10, totalBytes: 10, done: true));
    await settle();
    await source.controllers[0].close();
    await settle();

    expect(source.started, <int>[1, 2], reason: 'التانية لازم تبدأ لوحدها');
    expect(manager.tasks[0].status, DownloadStatus.done);
    expect(manager.tasks[1].status, DownloadStatus.running);
  });

  test('قطع الاتصال في نص التنزيل: رسالة عربية مفهومة بدل نص تقني', () async {
    await manager.enqueue(surahId: 3, reciterId: 7);
    source.controllers.single.addError(
        Exception('SocketException: Connection reset by peer (OS Error: ...)'));
    await settle();
    await settle();

    final task = manager.tasks.single;
    expect(task.status, DownloadStatus.failed);
    expect(task.error, isNotNull);
    expect(task.error, isNot(contains('SocketException')),
        reason: 'المستخدم عربي ومش المفروض يشوف نص تقني إنجليزي');
    expect(task.error, contains('الاتصال'));
  });

  test('إلغاء تنزيل شغّال وبعدها طلبه تاني بيبدأ من الأول', () async {
    await manager.enqueue(surahId: 4, reciterId: 7);
    source.controllers.single
        .add(const DownloadProgress(receivedBytes: 40, totalBytes: 100));
    await settle();

    await manager.cancel(manager.tasks.single);
    await settle();
    expect(manager.tasks, isEmpty);
    expect(source.cancelled, contains(4));

    await manager.enqueue(surahId: 4, reciterId: 7);
    await settle();
    expect(source.started, <int>[4, 4], reason: 'الطلب الجديد لازم يبدأ تنزيل');
    expect(manager.tasks.single.status, DownloadStatus.running);
  });

  test('قفل التطبيق والتنزيل شغال: المهمة ترجع للطابور وتكمّل بعد الفتح',
      () async {
    await manager.enqueue(surahId: 5, reciterId: 7);
    source.controllers.single
        .add(const DownloadProgress(receivedBytes: 30, totalBytes: 90));
    await settle();

    // إعادة فتح التطبيق: مدير جديد يقرأ المحفوظ.
    final reopened = DownloadManager(source: source, isSupported: true);
    await reopened.load();
    await settle();

    expect(reopened.tasks.single.status, DownloadStatus.running,
        reason: 'المهمة اللي كانت شغالة ترجع للطابور وتشتغل تاني');
    expect(source.started, <int>[5, 5]);
    reopened.dispose();
  });

  test('تنزيل شغال + تشغيل تلاوة في نفس الوقت: الاتنين بيكملوا', () async {
    final handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    final pageManager = PageManager();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.currentRecitator.value =
        Recitator(id: 92, name: 'ياسر الدوسري');

    await manager.enqueue(surahId: 6, reciterId: 92);
    await pageManager
        .playSurah(Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة'));

    source.controllers.single
        .add(const DownloadProgress(receivedBytes: 50, totalBytes: 100));
    await settle();

    expect(manager.tasks.single.status, DownloadStatus.running);
    expect(manager.tasks.single.fraction, 0.5,
        reason: 'تشغيل التلاوة ما يوقفش التنزيل');
    expect(handler.queue.value.map((item) => item.id), contains('001'));
  });

  test('الراديو بعد التلاوة: قائمة السور بتتفضّى والبثّ يشتغل لوحده', () async {
    final handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    final pageManager = PageManager();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.currentRecitator.value =
        Recitator(id: 92, name: 'ياسر الدوسري');

    await pageManager
        .playSurah(Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة'));
    await pageManager.playRadio(
        title: 'ماهر المعيقلي', url: 'https://example.invalid/r', id: 63);

    expect(handler.commands, contains('removeAll'));
    expect(handler.commands, contains('playRadio'));
  });

  // عيب: إلغاء تنزيل شغّال كان بيسيب الملف الناقص على الجهاز (المصدر كان
  // بيتنضّف بعد إلغاء الاشتراك، فعلامة الإلغاء توصل متأخرة).
  test('إلغاء تنزيل شغّال من المدير بيمسح الملف الناقص من الجهاز', () async {
    final temp = await Directory.systemTemp.createTemp('tarteel-cancel-test');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });
    final chunks = StreamController<List<int>>();
    final realSource = Mp3QuranSource(
      client: MockClient.streaming((request, bodyStream) async {
        if (request.url.toString().contains('/api/v3/reciters')) {
          return http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode('{"reciters":[]}')),
            200,
          );
        }
        return http.StreamedResponse(chunks.stream, 200, contentLength: 200);
      }),
      directory: () async => temp,
    );
    final realManager = DownloadManager(source: realSource, isSupported: true);
    addTearDown(realManager.dispose);

    await realManager.enqueue(surahId: 7, reciterId: 163);
    chunks.add(List<int>.filled(40, 1));
    await Future<void>.delayed(const Duration(milliseconds: 30));

    final file = await realSource.fileFor(7, 163);
    expect(await file.exists(), isTrue, reason: 'التنزيل بدأ وكتب بايتات');

    await realManager.cancel(realManager.tasks.single);
    await chunks.close();
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(await file.exists(), isFalse,
        reason: 'الملف الناقص لازم يتمسح بعد الإلغاء');
    expect(realManager.tasks, isEmpty);
  });

  // عيب ١٢: الاستئناف كان بيرجع من ٠٪. mp3quran بيرد ٢٠٦ على Range،
  // فالتنزيل بيكمل من آخر بايت.
  test('إيقاف التنزيل واستئنافه بيكمّل من آخر بايت مش من الأول', () async {
    final temp = await Directory.systemTemp.createTemp('tarteel-resume-test');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });
    final requests = <http.BaseRequest>[];
    final controllers = <StreamController<List<int>>>[];
    final resumeSource = Mp3QuranSource(
      client: MockClient.streaming((request, bodyStream) async {
        if (request.url.toString().contains('/api/v3/reciters')) {
          return http.StreamedResponse(
            Stream<List<int>>.value(utf8.encode('{"reciters":[]}')),
            200,
          );
        }
        requests.add(request);
        final controller = StreamController<List<int>>();
        controllers.add(controller);
        final range = request.headers['Range'];
        if (range == null) {
          return http.StreamedResponse(controller.stream, 200,
              contentLength: 100);
        }
        final start =
            int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)!.group(1)!);
        return http.StreamedResponse(controller.stream, 206,
            contentLength: 100 - start,
            headers: <String, String>{'content-range': 'bytes $start-99/100'});
      }),
      directory: () async => temp,
    );
    final resumeManager =
        DownloadManager(source: resumeSource, isSupported: true);
    addTearDown(resumeManager.dispose);

    await resumeManager.enqueue(surahId: 9, reciterId: 163);
    for (var i = 0; i < 40 && controllers.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(controllers, isNotEmpty, reason: 'الطلب الأول لازم يبدأ');
    controllers[0].add(List<int>.filled(40, 7));
    await Future<void>.delayed(const Duration(milliseconds: 40));

    await resumeManager.pause(resumeManager.tasks.single);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    final file = await resumeSource.fileFor(9, 163);
    expect(await file.length(), 40, reason: 'الجزء النازل لازم يتحفظ');

    await resumeManager.resume(resumeManager.tasks.single);
    for (var i = 0; i < 40 && controllers.length < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(requests.length, 2);
    expect(requests[1].headers['Range'], 'bytes=40-',
        reason: 'الطلب التاني لازم يطلب الباقي بس');
    expect(resumeManager.tasks.single.receivedBytes, 40,
        reason: 'التقدم يبدأ من ٤٠ مش من صفر');

    controllers[1].add(List<int>.filled(60, 7));
    await controllers[1].close();
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(await file.length(), 100);
    expect(resumeManager.tasks.single.status, DownloadStatus.done);
  });

  // عيب ١٣: السورة اللي اتنزّلت بعد ما دخلت قائمة التشغيل كانت بتفضل
  // بتتسمع من الشبكة. المسار المحلي بقى بيتقرأ وقت التشغيل.
  test('السورة المنزّلة بتتشغل من الملف المحلي حتى لو دخلت القائمة قبل التنزيل',
      () async {
    final localSource = _LocalSource();
    final localManager =
        DownloadManager(source: localSource, isSupported: true);
    addTearDown(localManager.dispose);
    if (getIt.isRegistered<DownloadManager>()) {
      getIt.unregister<DownloadManager>();
    }
    getIt.registerSingleton<DownloadManager>(localManager);

    final handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    final pageManager = PageManager();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.currentRecitator.value =
        Recitator(id: 92, name: 'ياسر الدوسري');

    final surah = Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة');
    await pageManager.playSurah(surah);
    expect(handler.queue.value.single.extras?['url'], startsWith('http'));

    // التنزيل خلص بعد ما السورة كانت في القائمة.
    await localManager.enqueue(surahId: 1, reciterId: 92);
    localSource.controllers.single.add(
        const DownloadProgress(receivedBytes: 10, totalBytes: 10, done: true));
    await settle();
    localSource.path = '/tmp/tarteel/audio/92/001.mp3';
    // R6: المشغّل بقى يتحقق من وجود الملف وحجمه (١٠ بايت هنا) قبل ما يستخدمه.
    final localFile = File(localSource.path!);
    localFile.parent.createSync(recursive: true);
    localFile.writeAsBytesSync(List<int>.filled(10, 0));

    await pageManager.playSurah(surah);
    expect(
      handler.queue.value.single.extras?['url'],
      Uri.file('/tmp/tarteel/audio/92/001.mp3').toString(),
      reason: 'التشغيل لازم يقرأ الملف المنزّل وقت التشغيل',
    );
    expect(handler.commands, contains('skipToQueueItem:0'));
  });
}
