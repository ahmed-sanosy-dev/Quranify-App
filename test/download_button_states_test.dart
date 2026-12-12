// R2 (١٢ ديسمبر ٢٠٢٦): حالات زر التنزيل الثلاث في شاشة المشغّل.
//
// القياس على الجهاز على 9ad2d2c قال إن التنزيل خلص (793327 بايت) والزر لسه
// بيقول «تنزيل السورة» عند t=5s و10s و20s. الاختبار ده بيحسم هل التحول بيحصل
// فعلًا في الكود، وبيمشي مسار المستخدم: الصفحة الأول، بعدها التشغيل، بعدها
// الضغط على الزر، وبعدها التنزيل بيخلص.
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/surah_page.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';
import 'helpers/just_audio_ordering_handler.dart';

/// مصدر تنزيل بنتحكم في تدفّقه: بنبدأ المهمة، وبعدين إحنا اللي بنعلن الخلاص.
class _ControlledSource implements DownloadSource, LocalFileDownloadSource {
  /// الأزواج (قارئ:سورة) اللي ملفها موجود على «القرص».
  final Set<String> onDisk = <String>{};

  @override
  Future<String?> localPathFor({
    required int surahId,
    required int reciterId,
  }) async =>
      onDisk.contains('$reciterId:$surahId')
          ? '/tmp/audio_v2/$reciterId/${surahId.toString().padLeft(3, '0')}.mp3'
          : null;

  final Map<String, StreamController<DownloadProgress>> _controllers =
      <String, StreamController<DownloadProgress>>{};
  final List<String> started = <String>[];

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

  void progress(int surahId, int reciterId, int received, int total) {
    _controllers['$reciterId:$surahId']
        ?.add(DownloadProgress(receivedBytes: received, totalBytes: total));
  }

  void complete(int surahId, int reciterId) {
    // زي المسار الحقيقي: الملف بيتكتب على القرص، وبعدها التقدّم بيعلن الخلاص.
    onDisk.add('$reciterId:$surahId');
    _controllers['$reciterId:$surahId']?.add(
      const DownloadProgress(receivedBytes: 10, totalBytes: 10, done: true),
    );
  }

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {}
}

class _FixedTilawa implements TilawaSource {
  @override
  Future<String> urlFor({
    required int reciterId,
    required int surahNumber,
  }) async =>
      'https://example.test/$reciterId/$surahNumber.mp3';
}

void main() {
  late JustAudioOrderingHandler handler;
  late PageManager pageManager;
  late DownloadManager manager;
  late _ControlledSource source;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = JustAudioOrderingHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<TilawaSource>()) getIt.unregister<TilawaSource>();
    getIt.registerSingleton<TilawaSource>(_FixedTilawa());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    pageManager = PageManager();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.currentRecitator.value =
        Recitator(id: 7, name: 'مشاري راشد العفاسي');
    pageManager.init();
    if (getIt.isRegistered<DownloadManager>()) {
      getIt.unregister<DownloadManager>();
    }
    source = _ControlledSource();
    manager = DownloadManager(source: source, isSupported: true);
    getIt.registerSingleton<DownloadManager>(manager);
    addTearDown(manager.dispose);
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: ViewShapeProvider(),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: const SurahPage(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  Future<void> startPlaying(WidgetTester tester) async {
    // ممنوع Future.delayed جوه testWidgets: الزمن وهمي ومابيتقدّمش غير بالـpump.
    await pageManager.playSurah(
      Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
  }

  testWidgets('الزر بيتحول لـ«التنزيلات» لما التنزيل يخلص', (tester) async {
    await pumpPage(tester);
    await startPlaying(tester);

    expect(find.byTooltip('تنزيل السورة'), findsOneWidget);

    await tester.tap(find.byTooltip('تنزيل السورة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    // ٢) أثناء التنزيل: سبينر، ومفيش زر «تنزيل السورة».
    expect(source.started, ['7:1']);
    expect(find.byTooltip('تنزيل السورة'), findsNothing,
        reason: 'أثناء التنزيل لازم يبقى سبينر مش زر التنزيل');
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );

    // ٣) بعد ما يخلص: «التنزيلات».
    source.complete(1, 7);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.byTooltip('التنزيلات'), findsOneWidget,
        reason: 'بعد اكتمال التنزيل الزر لازم يبقى مدخل صفحة التنزيلات');
    expect(find.byTooltip('تنزيل السورة'), findsNothing);
  });

  testWidgets('تغيير القارئ بعد التنزيل بيرجّع زر «تنزيل السورة»',
      (tester) async {
    await pumpPage(tester);
    await startPlaying(tester);
    await tester.tap(find.byTooltip('تنزيل السورة'));
    await tester.pump();
    source.complete(1, 7);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byTooltip('التنزيلات'), findsOneWidget);

    // القارئ بقى ٣: تنزيل العفاسي مش هو المطلوب للقارئ الجديد.
    pageManager.currentRecitator.value = Recitator(id: 3, name: 'عبد الباسط');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.byTooltip('تنزيل السورة'), findsOneWidget,
        reason: 'مهمة قارئ تاني مش المفروض تظهر كأنها تنزيل القارئ الحالي');
  });

  testWidgets('بعد إعادة تشغيل التطبيق: ملف على القرص ومفيش مهام → «التنزيلات»',
      (tester) async {
    // الحالة الواقعية: مفيش أي مهمة نشطة ولا محفوظة، والملف موجود على القرص.
    source.onDisk.add('7:1');
    expect(manager.tasks, isEmpty);

    await pumpPage(tester);
    await startPlaying(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.byTooltip('التنزيلات'), findsOneWidget,
        reason: 'الحقيقة على القرص، مش قائمة المهام');
  });

  testWidgets('ملف موجود + مهمة جارية لقارئ تاني → «التنزيلات»',
      (tester) async {
    source.onDisk.add('7:1');
    await manager.enqueue(surahId: 1, reciterId: 3);
    await tester.pump();

    await pumpPage(tester);
    await startPlaying(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.byTooltip('التنزيلات'), findsOneWidget);
  });

  testWidgets('مفيش ملف + مهمة جارية → سبينر', (tester) async {
    await manager.enqueue(surahId: 1, reciterId: 7);
    await tester.pump();

    await pumpPage(tester);
    await startPlaying(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.byTooltip('تنزيل السورة'), findsNothing);
    expect(find.byTooltip('التنزيلات'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
  });

  testWidgets('مفيش ملف ولا مهام → «تنزيل السورة»', (tester) async {
    await pumpPage(tester);
    await startPlaying(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(find.byTooltip('تنزيل السورة'), findsOneWidget);
    expect(find.byTooltip('التنزيلات'), findsNothing);
  });
}
