// ت٣ (طلب أحمد، ١٠ ديسمبر ٢٠٢٦): تنزيل السور. قبل كده مفيش أي مكان في
// التطبيق بيطلب تنزيل، والمشغّل ما كانش بيقرا الملف المنزَّل أصلًا.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/mp3quran_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مصدر وهمي: بيسجّل الطلب، وبيقول فيه ملف محلي للسورة اللي نزّلتها.
class _FakeLocalSource implements LocalFileDownloadSource {
  _FakeLocalSource(this.path);

  final String? path;
  int starts = 0;

  @override
  Stream<DownloadProgress> start(
      {required int surahId, required int reciterId}) async* {
    starts++;
    yield const DownloadProgress(
        receivedBytes: 100, totalBytes: 100, done: true);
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
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // R6: المشغّل بقى يتحقق من وجود الملف وحجمه قبل ما يرجع المسار المحلي،
    // فالمصدر الوهمي لازم يكون بيكتب ملف حقيقي بالحجم المتوقع.
    final file = File('/tmp/audio/7/112.mp3');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(List<int>.filled(2048, 0));
  });

  test('السورة قبل التنزيل مالهاش ملف محلي', () async {
    final manager = DownloadManager(
        source: _FakeLocalSource('/tmp/audio/7/112.mp3'), isSupported: true);
    await manager.load();
    expect(await manager.localPathFor(112, 7), isNull);
    expect(manager.isDownloaded(112, 7), isFalse);
  });

  test('بعد ما التنزيل يخلص المسار المحلي بيتعرّف', () async {
    final manager = DownloadManager(
        source: _FakeLocalSource('/tmp/audio/7/112.mp3'), isSupported: true);
    await manager.load();
    await manager.enqueue(surahId: 112, reciterId: 7);
    // الطابور بيشتغل بعد ما يخلص؛ بنستنى الحالة النهائية.
    for (var i = 0; i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      if (manager.isDownloaded(112, 7)) break;
    }
    expect(manager.isDownloaded(112, 7), isTrue);
    expect(await manager.localPathFor(112, 7), '/tmp/audio/7/112.mp3');
  });

  test('مصدر mp3quran بيرجّع مسار الملف لما يكون موجود', () async {
    final dir = await Directory.systemTemp.createTemp('tarteel-dl');
    addTearDown(() => dir.delete(recursive: true));
    final source = Mp3QuranSource(directory: () async => dir);

    expect(await source.localPathFor(surahId: 112, reciterId: 7), isNull);

    final file = await source.fileFor(112, 7);
    await file.create(recursive: true);
    await file.writeAsBytes(<int>[0x49, 0x44, 0x33]); // «ID3»
    expect(await source.localPathFor(surahId: 112, reciterId: 7), file.path);
  });

  test('المدير ما بيقولش مسار من مصدر ما بيعرفش الملفات المحلية', () async {
    final manager =
        DownloadManager(source: _NoLocalSource(), isSupported: true);
    await manager.load();
    await manager.enqueue(surahId: 1, reciterId: 7);
    expect(await manager.localPathFor(1, 7), isNull);
  });
}

class _NoLocalSource implements DownloadSource {
  @override
  Stream<DownloadProgress> start(
          {required int surahId, required int reciterId}) =>
      const Stream<DownloadProgress>.empty();

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {}
}
