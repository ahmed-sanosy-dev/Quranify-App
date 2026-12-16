// صور الثيمات والشريط العائم للمراجعة بالعين (٣٩٠×٨٤٤، صورة ٢×).
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _T extends PageManager {
  @override
  void init() {}
}

const Size kPhone390 = Size(390, 844);
const Key _kShot = Key('shot');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = File('/tmp/f1.ttf');
    if (font.existsSync()) {
      final loader = FontLoader(TarteelTokens.bodyFontFamily)
        ..addFont(Future<ByteData>.value(
          ByteData.view(font.readAsBytesSync().buffer),
        ));
      await loader.load();
    }
    final icons = File(
        '/home/sandbox/dev/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(
          ByteData.view(icons.readAsBytesSync().buffer),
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
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> capture(WidgetTester tester, String name) async {
    final exception = tester.takeException();
    if (exception != null) fail('$name: استثناء أثناء الرسم: $exception');
    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(_kShot));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) {
        // ignore: avoid_print
        print('SHOT $name: toByteData null');
        return;
      }
      final dir = Directory('/tmp/review');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final file = File('${dir.path}/$name.png');
      file.writeAsBytesSync(Uint8List.view(data.buffer));
      // ignore: avoid_print
      print('SHOT $name bytes=${file.lengthSync()} path=${file.path}');
    });
  }

  void registerAudio() {
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _T());
    if (!getIt.isRegistered<ReminderSettings>()) {
      getIt.registerSingleton<ReminderSettings>(ReminderSettings());
    }
    // إعدادات المواقيت: صفوف «صوت الأذان» و«مواقيت الصلاة» بتقرا منها، وبدونها
    // الصورة بتطلع بقيم احتياطية مش اللي المستخدم بيشوفها.
    if (!getIt.isRegistered<PrayerSettings>()) {
      getIt.registerSingleton<PrayerSettings>(PrayerSettings());
    }
  }

  Widget host(TarteelThemeSpec theme, Widget child) => RepaintBoundary(
        key: _kShot,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ar'),
          theme: theme.themeData,
          home: child,
        ),
      );

  for (final theme in kTarteelThemeSet) {
    testWidgets('الإعدادات بثيم ${theme.nameAr} ٣٩٠×٨٤٤', (tester) async {
      await phone(tester);
      registerAudio();
      final provider = ThemeProvider();
      await tester.runAsync(provider.init);
      await tester.runAsync(() => provider.selectTheme(theme.id));
      await tester.pumpWidget(ChangeNotifierProvider<ThemeProvider>.value(
        value: provider,
        child: ChangeNotifierProvider(
          create: (_) => ViewShapeProvider(),
          child: host(theme, const Scaffold(body: SettingsPage())),
        ),
      ));
      await settle(tester);
      await capture(tester, 'settings-${theme.id}');
    });
  }

  testWidgets('الشريط العائم فوق المحتوى ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(
      kMihrabTheme,
      Scaffold(
        extendBody: true,
        bottomNavigationBar: TarteelBottomNav(
          selectedIndex: 1,
          onSelected: (_) {},
          items: const <TarteelNavItem>[
            TarteelNavItem(
                tab: TarteelTab.prayerTimes,
                icon: Icons.access_time,
                label: 'المواقيت'),
            TarteelNavItem(
                tab: TarteelTab.mushaf, icon: Icons.menu_book, label: 'المصحف'),
            TarteelNavItem(
                tab: TarteelTab.qibla, icon: Icons.explore, label: 'القبلة'),
            TarteelNavItem(
                tab: TarteelTab.settings, icon: Icons.tune, label: 'الإعدادات'),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            for (var i = 0; i < 14; i++)
              Container(
                height: 64,
                margin: const EdgeInsets.only(bottom: 12),
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: kMihrabTheme.palette.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  'سورة رقم ${arabicDigits(i + 1)}',
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    color: kMihrabTheme.palette.text,
                  ),
                ),
              ),
          ],
        ),
      ),
    ));
    await settle(tester);
    await capture(tester, 'nav-bar-mihrab');
  });
}
