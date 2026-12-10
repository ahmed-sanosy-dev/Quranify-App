import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSource implements DownloadSource {
  final List<int> started = <int>[];
  final List<int> cancelled = <int>[];
  final List<StreamController<DownloadProgress>> controllers =
      <StreamController<DownloadProgress>>[];

  @override
  Stream<DownloadProgress> start({
    required int surahId,
    required int reciterId,
  }) {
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

  test('المهمة تبدأ فورًا وتصل إلى النجاح مع نسبة التقدم', () async {
    await manager.enqueue(surahId: 1, reciterId: 7);
    expect(source.started, <int>[1]);
    expect(manager.tasks.single.status, DownloadStatus.running);

    source.controllers.single.add(
      const DownloadProgress(receivedBytes: 50, totalBytes: 200),
    );
    await settle();
    expect(manager.tasks.single.fraction, 0.25);

    source.controllers.single.add(
      const DownloadProgress(receivedBytes: 200, totalBytes: 200, done: true),
    );
    await settle();
    await source.controllers.single.close();
    await settle();
    expect(manager.tasks.single.status, DownloadStatus.done);
    expect(manager.runningTask, isNull);
  });

  test('لا يبدأ تنزيل ثانٍ قبل انتهاء الأول', () async {
    await manager.enqueue(surahId: 1, reciterId: 7);
    await manager.enqueue(surahId: 2, reciterId: 7);
    expect(source.started, <int>[1]);
    expect(manager.tasks[1].status, DownloadStatus.queued);

    await source.controllers.first.close();
    await settle();
    expect(source.started, <int>[1, 2]);
    expect(manager.tasks[1].status, DownloadStatus.running);
  });

  test('الإيقاف يحفظ ما نزل والاستئناف يعيد التشغيل', () async {
    await manager.enqueue(surahId: 3, reciterId: 7);
    source.controllers.single.add(
      const DownloadProgress(receivedBytes: 40, totalBytes: 100),
    );
    await settle();

    await manager.pause(manager.tasks.single);
    expect(manager.tasks.single.status, DownloadStatus.paused);
    expect(manager.tasks.single.receivedBytes, 40);

    await manager.resume(manager.tasks.single);
    await settle();
    expect(manager.tasks.single.status, DownloadStatus.running);
    expect(source.started, <int>[3, 3]);
  });

  test('الإلغاء يزيل المهمة ويطلب مسح أثرها', () async {
    await manager.enqueue(surahId: 4, reciterId: 7);
    await manager.cancel(manager.tasks.single);
    await settle();
    expect(manager.tasks, isEmpty);
    expect(source.cancelled, <int>[4]);
  });

  test('الحذف الجماعي يفرّغ القائمة ويمسح كل أثر', () async {
    await manager.enqueue(surahId: 5, reciterId: 7);
    await source.controllers.first.close();
    await settle();
    await manager.enqueue(surahId: 6, reciterId: 7);
    await settle();

    await manager.deleteAll();
    await settle();
    expect(manager.tasks, isEmpty);
    expect(source.cancelled.toSet(), <int>{5, 6});
  });

  test('الفشل يحفظ الرسالة وإعادة المحاولة تعيد التشغيل', () async {
    await manager.enqueue(surahId: 8, reciterId: 7);
    source.controllers.single
        .addError(const DownloadUnavailable('انقطع الاتصال'));
    await settle();
    expect(manager.tasks.single.status, DownloadStatus.failed);
    expect(manager.tasks.single.error, 'انقطع الاتصال');

    await manager.resume(manager.tasks.single);
    await settle();
    expect(manager.tasks.single.status, DownloadStatus.running);
    expect(manager.tasks.single.error, isNull);
  });

  test('على منصة غير مدعومة تبقى المهمة في الطابور ولا يُنادى المصدر',
      () async {
    final unsupported = DownloadManager(source: source, isSupported: false);
    await unsupported.enqueue(surahId: 9, reciterId: 7);
    expect(unsupported.tasks.single.status, DownloadStatus.queued);
    expect(source.started, isEmpty);
    unsupported.dispose();
  });

  test('المهام محفوظة وتعود للطابور بعد إعادة التشغيل', () async {
    await manager.enqueue(surahId: 10, reciterId: 7);
    await source.controllers.single.close();
    await settle();

    final reloaded = DownloadManager(source: _FakeSource(), isSupported: false);
    await reloaded.load();
    expect(reloaded.tasks.single.surahId, 10);
    expect(reloaded.tasks.single.status, DownloadStatus.done);
    reloaded.dispose();
  });

  test('لا يكرّر مهمة قائمة لنفس السورة والقارئ', () async {
    await manager.enqueue(surahId: 11, reciterId: 7);
    await manager.enqueue(surahId: 11, reciterId: 7);
    expect(manager.tasks, hasLength(1));
  });
}
