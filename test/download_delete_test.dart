// R2 (١٢ ديسمبر ٢٠٢٦): حذف التنزيل لازم يمسح الملف، و«منزّلة» حقيقة القرص.
//
// شكوى أحمد على test3: نزّل سورة، داس على الـX في صفحة التنزيلات، السطر اختفى
// والملف فضل على القرص — فالزر فضل «التنزيلات» بعلامة صح للأمام، ومفيش طريقة
// ينزّلها تاني.
//
// الملف ده اختبارات `test()` عادية (مفيش ويدجت): IO حقيقي على القرص جوه
// `testWidgets` بيعلّق لأن الزمن وهمي. ترتيب زر التنزيل نفسه متغطّي في
// download_button_states_test.dart بمصدر في الذاكرة.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DiskSource implements DownloadSource, LocalFileDownloadSource {
  _DiskSource(this.root);

  final Directory root;
  final Map<String, StreamController<DownloadProgress>> _controllers =
      <String, StreamController<DownloadProgress>>{};
  final List<String> started = <String>[];

  String pathFor(int surahId, int reciterId) =>
      '${root.path}/audio_v2/$reciterId/${surahId.toString().padLeft(3, '0')}.mp3';

  @override
  String? cachedPathFor({required int surahId, required int reciterId}) =>
      pathFor(surahId, reciterId);

  @override
  Future<String?> localPathFor({
    required int surahId,
    required int reciterId,
  }) async {
    final path = pathFor(surahId, reciterId);
    return await File(path).exists() ? path : null;
  }

  File seed(int surahId, int reciterId, {int bytes = 64}) {
    final file = File(pathFor(surahId, reciterId));
    file.createSync(recursive: true);
    file.writeAsBytesSync(List<int>.filled(bytes, 7));
    return file;
  }

  @override
  Stream<DownloadProgress> start({
    required int surahId,
    required int reciterId,
  }) {
    started.add('$reciterId:$surahId');
    final controller = StreamController<DownloadProgress>();
    _controllers['$reciterId:$surahId'] = controller;
    return controller.stream;
  }

  void emitDone(int surahId, int reciterId) {
    _controllers['$reciterId:$surahId']?.add(
      const DownloadProgress(receivedBytes: 64, totalBytes: 64, done: true),
    );
  }

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {}

  Future<void> closeAll() async {
    for (final controller in _controllers.values) {
      if (!controller.isClosed) await controller.close();
    }
  }
}

void main() {
  late Directory root;
  late _DiskSource source;
  late DownloadManager manager;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    root = await Directory.systemTemp.createTemp('tarteel-delete-test');
    source = _DiskSource(root);
    manager = DownloadManager(source: source, isSupported: true);
  });

  tearDown(() async {
    manager.dispose();
    await source.closeAll();
    if (await root.exists()) await root.delete(recursive: true);
  });

  test('(أ) تنزيل ثم حذف: الملف بيتشال والزر يبقى يقدر ينزّل تاني', () async {
    await manager.enqueue(surahId: 1, reciterId: 7);
    source.seed(1, 7);
    source.emitDone(1, 7);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final file = File(source.pathFor(1, 7));
    expect(file.existsSync(), isTrue);
    expect(manager.isDownloadedSync(1, 7), isTrue);
    expect(manager.tasks.single.isFinished, isTrue);

    // نفس اللي زر X في صفحة التنزيلات بيناديه.
    await manager.cancel(manager.tasks.first);

    expect(file.existsSync(), isFalse, reason: 'الحذف لازم يمسح الملف');
    expect(manager.isDownloadedSync(1, 7), isFalse);
    expect(manager.tasks, isEmpty);

    // وتقدر تنزّلها تاني.
    await manager.enqueue(surahId: 1, reciterId: 7);
    expect(manager.tasks, hasLength(1),
        reason: 'بعد المسح تقدر تطلب التنزيل تاني');
    expect(manager.tasks.single.isFinished, isFalse);
  });

  test('(ب) ملف على القرص ومفيش مهام → «منزّلة»', () {
    source.seed(1, 7);
    expect(manager.tasks, isEmpty);
    expect(manager.isDownloadedSync(1, 7), isTrue);
  });

  test('(ج) حذف ثم إعادة تشغيل: مش منزّلة', () async {
    source.seed(1, 7);
    await manager.enqueue(surahId: 1, reciterId: 7);
    source.emitDone(1, 7);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await manager.cancel(manager.tasks.first);

    // مدير جديد على نفس المصدر (إعادة تشغيل). القديم بيفضل لحد tearDown.
    manager = DownloadManager(source: source, isSupported: true);
    await manager.load();
    expect(manager.isDownloadedSync(1, 7), isFalse);
  });

  test('(د) ملف صفر بايت (أو متمسوح من مدير الملفات) مش «منزّلة»', () {
    source.seed(1, 7, bytes: 0);
    expect(manager.isDownloadedSync(1, 7), isFalse);

    source.seed(1, 7);
    expect(manager.isDownloadedSync(1, 7), isTrue);
    File(source.pathFor(1, 7)).deleteSync();
    expect(manager.isDownloadedSync(1, 7), isFalse);
  });

  test('(هـ) deleteAll بيمسح الملفات كمان', () async {
    await manager.enqueue(surahId: 1, reciterId: 7);
    source.seed(1, 7);
    source.emitDone(1, 7);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await manager.enqueue(surahId: 2, reciterId: 7);
    source.seed(2, 7);
    source.emitDone(2, 7);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await manager.deleteAll();

    expect(File(source.pathFor(1, 7)).existsSync(), isFalse);
    expect(File(source.pathFor(2, 7)).existsSync(), isFalse);
    expect(manager.isDownloadedSync(1, 7), isFalse);
    expect(manager.tasks, isEmpty);
  });
}
