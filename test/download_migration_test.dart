// هجرة تنزيلات النسخة القديمة (١٢ ديسمبر ٢٠٢٦).
//
// قبل الإصلاح كان التنزيل بياخد رابطه من فهرس mp3quran، و١١ قارئ كانوا
// بينزّلوا صوت قارئ تاني. الملفات دي لسه على القرص بنفس مسار التشغيل،
// فبنمسح `<جذر>/audio/` مرة واحدة وننقل التنزيل الجديد لـ`<جذر>/audio_v2/`.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/mp3quran_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoPurger implements DownloadSource {
  @override
  Stream<DownloadProgress> start({
    required int surahId,
    required int reciterId,
  }) =>
      const Stream<DownloadProgress>.empty();

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {}
}

void main() {
  late Directory root;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    root = await Directory.systemTemp.createTemp('tarteel-migration-test');
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  Mp3QuranSource buildSource() => Mp3QuranSource(directory: () async => root);

  Future<DownloadManager> buildManager({DownloadSource? source}) async {
    final manager = DownloadManager(
      source: source ?? buildSource(),
      isSupported: true,
    );
    addTearDown(manager.dispose);
    return manager;
  }

  test('بيمسح <جذر>/audio القديم ويسيب أي مجلد تاني', () async {
    final legacyDir = Directory('${root.path}/audio/7');
    await legacyDir.create(recursive: true);
    final legacyFile = File('${legacyDir.path}/001.mp3');
    await legacyFile.writeAsBytes(<int>[1, 2, 3]);
    // ملف بره مجلد التنزيلات القديم: ما يتمسحش.
    final keep = File('${root.path}/keep.txt');
    await keep.writeAsString('x');

    final manager = await buildManager();
    await manager.migrateLegacyDownloads();

    expect(await Directory('${root.path}/audio').exists(), isFalse,
        reason: 'مجلد التنزيلات القديم لازم يتشال');
    expect(await legacyFile.exists(), isFalse);
    expect(await keep.exists(), isTrue, reason: 'مفيش مسح بره audio/');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(DownloadManager.migrationFlagKey), isTrue);
  });

  test('localPathFor بيرجّع مسار audio_v2 مش audio', () async {
    final source = buildSource();
    final file = await source.fileFor(1, 7);
    expect(file.path, endsWith('/audio_v2/7/001.mp3'));
    expect(await source.localPathFor(surahId: 1, reciterId: 7), isNull);

    await file.writeAsBytes(<int>[1, 2, 3]);
    expect(
      await source.localPathFor(surahId: 1, reciterId: 7),
      endsWith('/audio_v2/7/001.mp3'),
    );
  });

  test('بتحصل مرة واحدة بس — تشغيل تاني ما بيمسحش', () async {
    final manager = await buildManager();
    await manager.migrateLegacyDownloads();

    // ملف قديم ظهر بعد الهجرة (مثلًا تنزيل قديم اتأخر): بيفضل.
    final legacyDir = Directory('${root.path}/audio/7');
    await legacyDir.create(recursive: true);
    final late = File('${legacyDir.path}/002.mp3');
    await late.writeAsBytes(<int>[9]);

    await manager.migrateLegacyDownloads();

    expect(await late.exists(), isTrue);
    expect(await Directory('${root.path}/audio').exists(), isTrue);
  });

  test('مصدر مش بيقدر يمسح: الهجرة بتعدّي بهدوء بلا علامة', () async {
    final manager = await buildManager(source: _NoPurger());
    await manager.migrateLegacyDownloads();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(DownloadManager.migrationFlagKey), isNull);
  });
}
