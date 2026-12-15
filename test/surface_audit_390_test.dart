// تدقيق الأسطح على ٣٩٠×٨٤٤: كل سطح بيترسم ويصوّر PNG، وأي overflow بيفشل.
//
// الهدف: نشوف بعيننا كل سطح على نفس المقاس اللي أحمد بيقيس عليه، ونمسك أي
// عنصر بيطلع برة الشاشة قبل ما حد يشوفه. الصور بتتحفظ في /tmp/surfaces.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/pages/downloads_page.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'helpers/fake_audio_handler.dart';

class _SilentSource implements DownloadSource {
  @override
  Stream<DownloadProgress> start({
    required int surahId,
    required int reciterId,
  }) =>
      const Stream<DownloadProgress>.empty();

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {}
}

class _T extends PageManager {
  @override
  void init() {}
}

/// مقاس شاشة أحمد: ٣٩٠×٨٤٤.
const Size kPhone390 = Size(390, 844);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
    // الخط العربي مش مربوط في الريبو (TarteelTokens بيعلن عائلة مش موجودة في
    // pubspec)، فاختبارات Flutter بترسم مربعات. لو فيه خط على الجهاز بنحمّله
    // للصور بس — الاختبار نفسه ما بيعتمدش عليه.
    final font = File('/tmp/f1.ttf');
    if (font.existsSync()) {
      final loader = FontLoader('IBMPlexSansArabic')
        ..addFont(Future<ByteData>.value(
          ByteData.view(font.readAsBytesSync().buffer),
        ));
      await loader.load();
    }
  });

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = kPhone390;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump();
    }
  }

  /// يحفظ صورة السطح ويرمي لو فيه overflow اترصد أثناء الرسم.
  Future<void> capture(WidgetTester tester, String name) async {
    final exception = tester.takeException();
    if (exception != null) {
      fail('$name: فيه استثناء أثناء الرسم: $exception');
    }
    final boundary = tester.binding.renderViewElement?.findRenderObject();
    if (boundary is! RenderObject) return;
    final repaint = _findRepaintBoundary(boundary);
    if (repaint == null) return;
    await tester.runAsync(() async {
      final image = await repaint.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      final dir = Directory('/tmp/surfaces');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      File('${dir.path}/$name.png')
          .writeAsBytesSync(Uint8List.view(data.buffer));
    });
  }

  Widget host(Widget child) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: RepaintBoundary(child: child),
      );

  testWidgets('الأذكار ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(const AzkarPage()));
    await settle(tester);
    await capture(tester, '390-azkar');
  });

  testWidgets('مواقيت الصلاة ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    final settings = PrayerSettings();
    await tester.runAsync(settings.load);
    await tester.pumpWidget(host(PrayerTimesPage(
      settings: settings,
      now: DateTime(2026, 12, 10, 12),
    )));
    await settle(tester);
    await capture(tester, '390-prayer');
  });

  testWidgets('التنزيلات ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _T());
    final manager =
        DownloadManager(source: _SilentSource(), isSupported: false);
    addTearDown(manager.dispose);
    if (getIt.isRegistered<DownloadManager>()) {
      await getIt.unregister<DownloadManager>();
    }
    getIt.registerSingleton<DownloadManager>(manager);
    await tester.pumpWidget(host(const DownloadsPage()));
    await settle(tester);
    manager.seedDemoTasksForTest();
    await tester.pump();
    await settle(tester);
    await capture(tester, '390-downloads');
  });

  testWidgets('الختمة ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(
        KhatmaPage(store: KhatmaRunsStore(), now: DateTime(2026, 12, 10, 9))));
    await settle(tester);
    await capture(tester, '390-khatma');
  });

  testWidgets('التطبيق كامل: الرئيسية ثم الإعدادات ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    SharedPreferences.setMockInitialValues(
        <String, Object>{'isFirstTime': false});
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _T());

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: const MyApp(),
    ));
    await settle(tester);
    await capture(tester, '390-home');

    // تبويب الإعدادات: أزحم سطح في التطبيق.
    final settingsTab = find.text('الإعدادات');
    if (settingsTab.evaluate().isNotEmpty) {
      await tester.tap(settingsTab.first);
      await settle(tester);
      await capture(tester, '390-settings');
    }
  });
}

/// أول RepaintBoundary تحت الجذر (اللي بنلفّ بيه الشاشة).
RenderRepaintBoundary? _findRepaintBoundary(RenderObject root) {
  RenderRepaintBoundary? found;
  void visit(RenderObject node) {
    if (found != null) return;
    if (node is RenderRepaintBoundary) {
      found = node;
      return;
    }
    node.visitChildren(visit);
  }

  visit(root);
  return found;
}
