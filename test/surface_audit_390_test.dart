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
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/pages/downloads_page.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/reminder_settings.dart';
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
    // الخطوط من `assets/fonts` نفسها، وخط أيقونات Material من SDK فلاتر.
    //
    // مهم لفحص التسطير: من غير خط حقيقي الحروف بتطلع مربعات، والتسطير
    // الأصفر مابيترسمش — فالفحص بيعدّي وهو مش قايس حاجة (اتجرّب: الفحص عدّى
    // على نسخة الكارت المكسورة قبل تحميل الخطوط).
    const families = <String, List<String>>{
      'IBMPlexSansArabic': <String>[
        'assets/fonts/IBMPlexSansArabic-Regular.ttf',
        'assets/fonts/IBMPlexSansArabic-Medium.ttf',
        'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      ],
      'Amiri': <String>[
        'assets/fonts/Amiri-Regular.ttf',
        'assets/fonts/Amiri-Bold.ttf',
      ],
      'ReemKufi': <String>[
        'assets/fonts/ReemKufi-Regular.ttf',
        'assets/fonts/ReemKufi-Medium.ttf',
        'assets/fonts/ReemKufi-Bold.ttf',
      ],
    };
    for (final entry in families.entries) {
      final loader = FontLoader(entry.key);
      for (final path in entry.value) {
        if (!File(path).existsSync()) continue;
        loader.addFont(Future<ByteData>.value(
          ByteData.view(File(path).readAsBytesSync().buffer),
        ));
      }
      await loader.load();
    }
    const iconFont =
        '/home/sandbox/dev/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    if (File(iconFont).existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(
          ByteData.view(File(iconFont).readAsBytesSync().buffer),
        ));
      await loader.load();
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // صفحة الإعدادات بتقرا `ReminderSettings` من GetIt في `build`. من غير
    // التسجيل ده الرسم بيرمي استثناء، والفحص كان بيسجّله كفشل **أو** —
    // قبل تعديل الشريط — كان بيتخطى سطح الإعدادات بالكامل في صمت.
    if (!getIt.isRegistered<ReminderSettings>()) {
      getIt.registerSingleton<ReminderSettings>(ReminderSettings());
    }
  });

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

  /// يعدّ البكسلات الصفرا في الصورة ويرمي لو لقى ولا واحد.
  ///
  /// النص اللي مالوش `Material` فوقه فلاتر بترسمه بأسلوب التصحيح: تسطير
  /// **أصفر مزدوج** تحت السطر. ده سلوك فلاتر، مش ستايل — ظهر في كارت الجولة
  /// (٧٦٧٨ بكسل أصفر) لأنه كان بيتعرض في Stack فوق الـScaffold. الفحص هنا
  /// بيمنع العيلة كلها، ورسالة الفشل بتقول السطح وفين بالظبط.
  Future<void> expectNoDebugUnderline(ui.Image image, String name) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) return;
    final bytes = data.buffer.asUint8List();
    final width = image.width;
    final height = image.height;
    var count = 0;
    var minY = height;
    var maxY = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = (y * width + x) * 4;
        final r = bytes[i];
        final g = bytes[i + 1];
        final b = bytes[i + 2];
        if (r > 200 && g > 180 && b < 90) {
          count++;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }
    if (count == 0) return;
    fail('$name: $count بكسل أصفر (تسطير تصحيح) بين y=$minY وy=$maxY — '
        'نص بره Material. حط Material(type: transparency) حوالين الطبقة.');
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
      await expectNoDebugUnderline(image, name);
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

  // كارت الجولة: السطح اللي كشف العيب (٧٦٧٨ بكسل أصفر) لأنه بيتعرض في Stack
  // فوق الـScaffold، فمفيش Material فوقه.
  testWidgets('كارت الجولة ٣٩٠×٨٤٤: صفر تسطير تصحيح', (tester) async {
    await phone(tester);
    SharedPreferences.setMockInitialValues(
        <String, Object>{'isFirstTime': true});
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => PageManager());
    await tester.pumpWidget(RepaintBoundary(
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
        ],
        child: const MyApp(),
      ),
    ));
    await settle(tester);
    expect(find.text('فهمت'), findsOneWidget, reason: 'كارت الجولة مش ظاهر');
    await capture(tester, '390-tour-card');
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
    //
    // بنضغط الأيقونة مش النص: الشريط بيعرض اسم التبويب **المختار** بس،
    // فـ«الإعدادات» مش موجود في الشجرة قبل الضغط — والفحص كان بيتخطى
    // السطح ده في صمت.
    final settingsIcon = find.descendant(
      of: find.byType(TarteelBottomNav),
      matching: find.byIcon(Icons.settings),
    );
    expect(settingsIcon, findsOneWidget,
        reason: 'أيقونة تبويب الإعدادات مش موجودة');
    await tester.tap(settingsIcon);
    await settle(tester);
    await capture(tester, '390-settings');

    // آخر الصفحة: لازم يبان حد المجموعة الأخير وآخر صف من غير فاصل.
    final settingsScroll = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Scrollable),
    );
    expect(settingsScroll, findsWidgets,
        reason: 'صفحة الإعدادات مش قابلة للتمرير');
    await tester.drag(settingsScroll.first, const Offset(0, -900));
    await settle(tester);
    await capture(tester, '390-settings-bottom');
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
