// إشعار «خلص التنزيل»: بيظهر مرة واحدة لما السورة تنزل، وما بيظهرش لو التنزيل
// فشل أو اتلغى. البوابة هنا وهمية وبتسجّل النداء، فالتأكيد على السلوك نفسه.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSource implements DownloadSource {
  final List<StreamController<DownloadProgress>> controllers =
      <StreamController<DownloadProgress>>[];

  @override
  Stream<DownloadProgress> start(
      {required int surahId, required int reciterId}) {
    final controller = StreamController<DownloadProgress>();
    controllers.add(controller);
    return controller.stream;
  }

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {}
}

/// بوابة تسجّل الإشعارات الفورية بدل ما تعرضها.
class _RecordingShower implements NotificationShower {
  final List<int> ids = <int>[];
  final List<String> titles = <String>[];
  final List<String> bodies = <String>[];

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    ids.add(id);
    titles.add(title);
    bodies.add(body);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeSource source;
  late _RecordingShower shower;
  late DownloadManager manager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    source = _FakeSource();
    shower = _RecordingShower();
    manager = DownloadManager(
      source: source,
      isSupported: true,
      notifications: shower,
    );
  });

  /// الوقت اللي الإشعار المحفوظ بيتنادى فيه بعد ما المجرى يقفل.
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  test('تنزيل ناجح بيعرض إشعار واحد فيه اسم السورة', () async {
    await manager.enqueue(surahId: 2, reciterId: 7);
    final controller = source.controllers.single;
    controller.add(const DownloadProgress(receivedBytes: 50, totalBytes: 100));
    controller.add(const DownloadProgress(
        receivedBytes: 100, totalBytes: 100, done: true));
    await controller.close();
    await settle();

    expect(shower.titles, hasLength(1), reason: 'إشعار واحد لكل سورة تنزّل');
    expect(shower.titles.single, contains('البقرة'));
    expect(shower.bodies.single, isNotEmpty);
    expect(shower.ids.single, kDownloadNotificationBaseId + 2,
        reason: 'لكل سورة معرّفها، عشان تنزيل سورتين يعرض إشعارين');
  });

  test('تنزيل فاشل ما بيعرضش إشعار', () async {
    await manager.enqueue(surahId: 2, reciterId: 7);
    final controller = source.controllers.single;
    controller.add(const DownloadProgress(
      receivedBytes: 10,
      totalBytes: 100,
      error: 'SocketException: Connection reset by peer',
    ));
    await controller.close();
    await settle();

    expect(shower.titles, isEmpty,
        reason: 'إشعار «خلص» على تنزيل فشل بيكذب على المستخدم');
  });

  test('تنزيل اتلغى ما بيعرضش إشعار', () async {
    await manager.enqueue(surahId: 3, reciterId: 7);
    final controller = source.controllers.single;
    controller.add(const DownloadProgress(receivedBytes: 30, totalBytes: 100));
    await manager.cancel(manager.tasks.single);
    await controller.close();
    await settle();

    expect(shower.titles, isEmpty);
  });

  test('من غير بوابة إشعارات التنزيل بيكمل عادي', () async {
    final plain = DownloadManager(source: source, isSupported: true);
    await plain.enqueue(surahId: 1, reciterId: 7);
    final controller = source.controllers.single;
    controller.add(
        const DownloadProgress(receivedBytes: 10, totalBytes: 10, done: true));
    await controller.close();
    await settle();

    expect(plain.tasks.single.status, DownloadStatus.done);
  });
}
