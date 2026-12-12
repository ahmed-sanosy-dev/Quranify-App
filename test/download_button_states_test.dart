// R2 (١٢ ديسمبر ٢٠٢٦): ترتيب زر التنزيل في شاشة المشغّل، على ملفات حقيقية
// بتتعمل بـIO متزامن (مفيش async جوه testWidgets — الزمن وهمي وبيعلّق).
//
// سلوك المدير نفسه (الحذف بيمسح الملف، والحجم صفر مش «منزّلة»، وإعادة
// التشغيل) متغطّي في test/download_delete_test.dart بـtest() عادي.
import 'dart:io';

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

import 'helpers/just_audio_ordering_handler.dart';

class _DiskSource implements DownloadSource, LocalFileDownloadSource {
  _DiskSource(this.root);

  final Directory root;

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
  }) =>
      const Stream<DownloadProgress>.empty();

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
  late _DiskSource source;
  late Directory root;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    root = await Directory.systemTemp.createTemp('tarteel-button-states');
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
    source = _DiskSource(root);
    manager = DownloadManager(source: source, isSupported: true);
    if (getIt.isRegistered<DownloadManager>()) {
      getIt.unregister<DownloadManager>();
    }
    getIt.registerSingleton<DownloadManager>(manager);
  });

  tearDown(() async {
    manager.dispose();
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<void> pumpPlayer(WidgetTester tester) async {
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
    await tester.pump(const Duration(milliseconds: 20));
    await pageManager.playSurah(
      Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة'),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
  }

  testWidgets('ملف على القرص → «التنزيلات»', (tester) async {
    source.seed(1, 7);
    await pumpPlayer(tester);
    expect(find.byTooltip('التنزيلات'), findsOneWidget);
    expect(find.byTooltip('تنزيل السورة'), findsNothing);
  });

  testWidgets('ملف صفر بايت → «تنزيل السورة»', (tester) async {
    source.seed(1, 7, bytes: 0);
    await pumpPlayer(tester);
    expect(find.byTooltip('تنزيل السورة'), findsOneWidget);
    expect(find.byTooltip('التنزيلات'), findsNothing);
  });

  testWidgets('مفيش ملف ولا مهام → «تنزيل السورة»', (tester) async {
    await pumpPlayer(tester);
    expect(find.byTooltip('تنزيل السورة'), findsOneWidget);
    expect(find.byTooltip('التنزيلات'), findsNothing);
  });

  testWidgets('ملف موجود لقارئ تاني مش بيخدع الزر', (tester) async {
    // ملف العفاسي (٧) موجود، والقارئ الحالي ٣ → لازم «تنزيل السورة».
    source.seed(1, 7);
    pageManager.currentRecitator.value = Recitator(id: 3, name: 'عبد الباسط');
    await pumpPlayer(tester);
    expect(find.byTooltip('تنزيل السورة'), findsOneWidget);
    expect(find.byTooltip('التنزيلات'), findsNothing);
  });
}
