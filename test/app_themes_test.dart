// الثيمات الأربعة (سبِك v5، القسم ١٧) والشريط السفلي العائم.
//
// ١٥ ديسمبر ٢٠٢٦: أحمد قال عن الشريط القديم «حاسسها غريبة» (138250773)،
// والتصميم بيقول الشريط يتعاد بناؤه: عائم ٦٢، زوايا ٢٢، مسافة ١٦/١٢، الحبّة
// للتبويب المختار بس، والباقي أيقونات ٢٢ مخفّفة، وستارة ١٠٦ فوقه.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _T extends PageManager {
  @override
  void init() {}
}

const List<TarteelNavItem> _items = <TarteelNavItem>[
  TarteelNavItem(icon: Icons.access_time, label: 'المواقيت'),
  TarteelNavItem(icon: Icons.menu_book, label: 'المصحف'),
  TarteelNavItem(icon: Icons.explore, label: 'القبلة'),
  TarteelNavItem(icon: Icons.tune, label: 'الإعدادات'),
];

Future<void> _pumpNav(WidgetTester tester, {int selected = 1}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    theme: kMihrabTheme.themeData,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('ar'),
    home: Scaffold(
      extendBody: true,
      bottomNavigationBar: TarteelBottomNav(
        items: _items,
        selectedIndex: selected,
        onSelected: (_) {},
      ),
      body: const SizedBox.expand(),
    ),
  ));
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('الثيمات', () {
    test('أربع ثيمات بألوان التصميم بالحرف، والافتراضي «ليلة المحراب»', () {
      expect(kTarteelThemeSet.length, 4);
      expect(kDefaultTarteelTheme.id, 'mihrab');

      void check(TarteelThemeSpec spec, int bg, int surface, int accent,
          int gold, Brightness brightness) {
        expect(spec.palette.background.toARGB32(), bg, reason: spec.id);
        expect(spec.palette.surface.toARGB32(), surface, reason: spec.id);
        expect(spec.palette.accent.toARGB32(), accent, reason: spec.id);
        expect(spec.palette.gold.toARGB32(), gold, reason: spec.id);
        expect(spec.brightness, brightness, reason: spec.id);
      }

      check(kMihrabTheme, 0xFF06120F, 0xFF0C211B, 0xFF2FD8A8, 0xFFE3BE7E,
          Brightness.dark);
      check(kWaraqTheme, 0xFFF4EEE0, 0xFFFFFCF4, 0xFF0B6B52, 0xFF8E6210,
          Brightness.light);
      check(kNiliTheme, 0xFF071521, 0xFF0D2130, 0xFF4E9FE0, 0xFFD9B26A,
          Brightness.dark);
      check(kAbbasiTheme, 0xFF150F16, 0xFF221523, 0xFFE38AA6, 0xFFE9BE93,
          Brightness.dark);
    });

    test('أسماء الثيمات بالعربي زي ما هي في التصميم', () {
      expect(kTarteelThemeSet.map((t) => t.nameAr).toList(),
          <String>['ليلة المحراب', 'ورق المصحف', 'نيلي', 'عبّاسي']);
    });

    test('المعرّف المجهول بيرجع للافتراضي بدل ما يرمي', () {
      expect(tarteelThemeById('nope').id, kDefaultTarteelTheme.id);
      expect(tarteelThemeById(null).id, kDefaultTarteelTheme.id);
    });

    test('الاختيار بيتحفظ وبيرجع بعد إعادة الفتح', () async {
      final provider = ThemeProvider();
      await provider.init();
      expect(provider.spec.id, 'mihrab');

      await provider.selectTheme('abbasi');
      expect(provider.spec.id, 'abbasi');

      final again = ThemeProvider();
      await again.init();
      expect(again.spec.id, 'abbasi');
    });

    test('كل ثيم بيبني ThemeData بلوحته هو', () {
      for (final spec in kTarteelThemeSet) {
        final data = spec.themeData;
        expect(
            data.colorScheme.primary.toARGB32(), spec.palette.accent.toARGB32(),
            reason: spec.id);
        expect(data.scaffoldBackgroundColor.toARGB32(),
            spec.palette.background.toARGB32(),
            reason: spec.id);
      }
    });
  });

  group('الشريط السفلي العائم', () {
    testWidgets('المقاسات: ٦٢ ارتفاع، ٢٢ زاوية، ١٦ من الجنبين و١٢ من تحت',
        (tester) async {
      await _pumpNav(tester);
      final bar = tester.getRect(find.byKey(TarteelBottomNav.barKey));
      expect(bar.height, 62);
      expect(bar.left, 16);
      expect(bar.right, 390 - 16);
      expect(bar.bottom, 844 - 12);

      final decoration = tester
          .widget<Container>(find.byKey(TarteelBottomNav.barKey))
          .decoration as BoxDecoration;
      final radius = decoration.borderRadius as BorderRadius;
      expect(radius.topLeft.x, 22);
      expect(radius.bottomRight.x, 22);
    });

    testWidgets('ستارة ١٠٦ بارتفاع بلون الخلفية فوق الشريط', (tester) async {
      await _pumpNav(tester);
      final scrim = tester.getRect(find.byKey(TarteelBottomNav.scrimKey));
      expect(scrim.height, 106);
      expect(scrim.bottom, 844);
      // الستارة بتغطي آخر ١٠٦ وأنيميشن الشريط جواها.
      final bar = tester.getRect(find.byKey(TarteelBottomNav.barKey));
      expect(scrim.top < bar.top, isTrue);
    });

    testWidgets('التبويب المختار بس هو اللي بيبقى حبّة باسمه', (tester) async {
      await _pumpNav(tester, selected: 1);
      // الاسم ظاهر للتبويب المختار.
      expect(find.text('المصحف'), findsOneWidget);
      // التلاتة التانية أيقونات بس، أسماؤهم في السيمانتكس مش في الشاشة.
      expect(find.text('المواقيت'), findsNothing);
      expect(find.text('القبلة'), findsNothing);
      expect(find.text('الإعدادات'), findsNothing);

      // الأيقونة النشطة ١٨ جوه الحبّة، والباقي ٢٢.
      final active = tester.widget<Icon>(find.byIcon(Icons.menu_book));
      expect(active.size, 17);
      final idle = tester.widget<Icon>(find.byIcon(Icons.explore));
      expect(idle.size, 22);
    });

    testWidgets('الترتيب من اليمين: المواقيت · المصحف · القبلة · الإعدادات',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpNav(tester);
      double centerX(String label) =>
          tester.getCenter(find.bySemanticsLabel(label)).dx;
      expect(centerX('المواقيت') > centerX('المصحف'), isTrue);
      expect(centerX('المصحف') > centerX('القبلة'), isTrue);
      expect(centerX('القبلة') > centerX('الإعدادات'), isTrue);
      handle.dispose();
    });

    testWidgets('كل تبويب عقدة سيمانتكس واحدة باسمه وحالته', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpNav(tester, selected: 2);
      for (final item in _items) {
        expect(find.bySemanticsLabel(item.label), findsOneWidget,
            reason: item.label);
      }
      final selectedNode = tester.getSemantics(find.bySemanticsLabel('القبلة'));
      expect(selectedNode.hasFlag(SemanticsFlag.isSelected), isTrue);
      final otherNode = tester.getSemantics(find.bySemanticsLabel('المصحف'));
      expect(otherNode.hasFlag(SemanticsFlag.isSelected), isFalse);
      handle.dispose();
    });

    testWidgets('الضغط على تبويب بيرجّع فهرسه', (tester) async {
      final tapped = <int>[];
      await tester.pumpWidget(MaterialApp(
        theme: kMihrabTheme.themeData,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        home: Scaffold(
          extendBody: true,
          bottomNavigationBar: TarteelBottomNav(
            items: _items,
            selectedIndex: 0,
            onSelected: tapped.add,
          ),
          body: const SizedBox.expand(),
        ),
      ));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.tune));
      await tester.pump();
      expect(tapped, <int>[3]);
    });
  });

  testWidgets('الإعدادات بتعرض بطاقات الثيمات الأربعة والاختيار بيتغيّر',
      (tester) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _T());
    if (!getIt.isRegistered<ReminderSettings>()) {
      getIt.registerSingleton<ReminderSettings>(ReminderSettings());
    }

    final themeProvider = ThemeProvider();
    // القناة الأصلية للودجت مش موجودة في الاختبار، والانتظار جوا fake async
    // بيعلّق؛ runAsync بيخلي النداء يخلص ويرجع false بهدوء.
    await tester.runAsync(themeProvider.init);
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: themeProvider.themeData,
        home: const Scaffold(body: SettingsPage()),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // الترويسة والقسم.
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(find.text('الثيم والأذان والقراءة والتنبيهات'), findsOneWidget);
    expect(find.text('الثيم'), findsOneWidget);

    // الأربعة ظاهرين بأسمائهم.
    for (final theme in kTarteelThemeSet) {
      expect(find.text(theme.nameAr), findsOneWidget, reason: theme.id);
      expect(find.bySemanticsLabel(theme.nameAr), findsOneWidget,
          reason: theme.id);
    }

    // «ليلة المحراب» مختار في الأول.
    expect(
        tester
            .getSemantics(find.bySemanticsLabel('ليلة المحراب'))
            .hasFlag(SemanticsFlag.isSelected),
        isTrue);

    await tester.tap(find.bySemanticsLabel('عبّاسي'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(themeProvider.spec.id, 'abbasi');

    // مفيش سويتش «الوضع الليلي» خلاص: الثيم هو المفتاح الوحيد.
    expect(find.text('الوضع الليلي'), findsNothing);
    handle.dispose();
  });
}
