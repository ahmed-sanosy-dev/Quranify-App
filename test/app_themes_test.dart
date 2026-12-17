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
  // ١٧ ديسمبر ٢٠٢٦: خمسة تبويبات بترتيب التطبيق بالحرف — مفضلة · المصحف ·
  // المواقيت · القبلة · الإعدادات. القايمة هنا نسخة من قايمة التطبيق، فلازم
  // تفضل بنفس الترتيب — وإلا التست بيختبر شريط مش موجود.
  TarteelNavItem(
      tab: TarteelTab.favorites, icon: Icons.favorite_border, label: 'مفضلة'),
  TarteelNavItem(
      tab: TarteelTab.mushaf, icon: Icons.menu_book, label: 'المصحف'),
  TarteelNavItem(
      tab: TarteelTab.prayerTimes, icon: Icons.access_time, label: 'المواقيت'),
  TarteelNavItem(tab: TarteelTab.qibla, icon: Icons.explore, label: 'القبلة'),
  TarteelNavItem(
      tab: TarteelTab.settings, icon: Icons.tune, label: 'الإعدادات'),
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
    test('الثيمات الأربعة بقيم جدول التوكنز v6 §١٨ بالحرف', () {
      expect(kTarteelThemeSet.length, 4);
      expect(kDefaultTarteelTheme.id, 'mihrab_night');

      int hex(Color c) => c.toARGB32();

      // ١ — ليلة المحراب (مع تصحيحات v6: المرتفع 123A31 والخافت 809A92).
      expect(kMihrabTheme.id, 'mihrab_night');
      expect(hex(kMihrabTheme.palette.background), 0xFF06120F);
      expect(hex(kMihrabTheme.palette.surface), 0xFF0C211B);
      expect(hex(kMihrabTheme.palette.raisedSurface), 0xFF123A31);
      expect(hex(kMihrabTheme.palette.text), 0xFFEDE6D8);
      expect(hex(kMihrabTheme.palette.secondaryText), 0xFF9BB0AA);
      expect(hex(kMihrabTheme.palette.mutedText!), 0xFF809A92);
      expect(hex(kMihrabTheme.palette.accent), 0xFF2FD8A8);
      expect(hex(kMihrabTheme.palette.gold), 0xFFE3BE7E);
      expect(hex(kMihrabTheme.palette.onAccentColor), 0xFF04130F);

      // ٢ — ورق المصحف.
      expect(kWaraqTheme.id, 'parchment');
      expect(kWaraqTheme.brightness, Brightness.light);
      expect(hex(kWaraqTheme.palette.background), 0xFFF4EEE0);
      expect(hex(kWaraqTheme.palette.surface), 0xFFFFFCF4);
      expect(hex(kWaraqTheme.palette.raisedSurface), 0xFFEADFC8);
      expect(hex(kWaraqTheme.palette.lineColor), 0xFFDCCFB4);
      expect(hex(kWaraqTheme.palette.accent), 0xFF0B6B52);
      expect(hex(kWaraqTheme.palette.accentDeepColor), 0xFF084F3D);
      expect(hex(kWaraqTheme.palette.gold), 0xFF845B0F);
      expect(hex(kWaraqTheme.palette.text), 0xFF16211D);
      expect(hex(kWaraqTheme.palette.secondaryText), 0xFF4A5A52);
      expect(hex(kWaraqTheme.palette.mutedText!), 0xFF58665E);
      expect(hex(kWaraqTheme.palette.danger), 0xFFB23B2E);
      expect(hex(kWaraqTheme.palette.onAccentColor), 0xFFFFFFFF);

      // ٣ — نيلي.
      expect(kNiliTheme.id, 'nile');
      expect(hex(kNiliTheme.palette.background), 0xFF071521);
      expect(hex(kNiliTheme.palette.surface), 0xFF0D2130);
      expect(hex(kNiliTheme.palette.raisedSurface), 0xFF123448);
      expect(hex(kNiliTheme.palette.lineColor), 0xFF1B3E52);
      expect(hex(kNiliTheme.palette.accent), 0xFF4E9FE0);
      expect(hex(kNiliTheme.palette.accentDeepColor), 0xFF2F79B8);
      expect(hex(kNiliTheme.palette.gold), 0xFFD9B26A);
      expect(hex(kNiliTheme.palette.text), 0xFFEDF3F8);
      expect(hex(kNiliTheme.palette.secondaryText), 0xFF9FB4C2);
      expect(hex(kNiliTheme.palette.mutedText!), 0xFF889CA9);
      expect(hex(kNiliTheme.palette.danger), 0xFFE4685F);
      expect(hex(kNiliTheme.palette.onAccentColor), 0xFF04121C);

      // ٤ — عبّاسي.
      expect(kAbbasiTheme.id, 'abbasid');
      expect(hex(kAbbasiTheme.palette.background), 0xFF150F16);
      expect(hex(kAbbasiTheme.palette.surface), 0xFF221523);
      expect(hex(kAbbasiTheme.palette.raisedSurface), 0xFF2E1C2E);
      expect(hex(kAbbasiTheme.palette.lineColor), 0xFF432C42);
      expect(hex(kAbbasiTheme.palette.accent), 0xFFE38AA6);
      expect(hex(kAbbasiTheme.palette.accentDeepColor), 0xFFC05F80);
      expect(hex(kAbbasiTheme.palette.gold), 0xFFE9BE93);
      expect(hex(kAbbasiTheme.palette.text), 0xFFF7F0F3);
      expect(hex(kAbbasiTheme.palette.secondaryText), 0xFFB9A3AE);
      expect(hex(kAbbasiTheme.palette.mutedText!), 0xFF99848F);
      expect(hex(kAbbasiTheme.palette.danger), 0xFFE4685F);
      expect(hex(kAbbasiTheme.palette.onAccentColor), 0xFF1A0A11);
    });

    test('on.accent مختلف لكل ثيم، مش لون واحد', () {
      final onAccent =
          kTarteelThemeSet.map((t) => t.palette.onAccentColor).toSet();
      expect(onAccent.length, 4);
    });

    test('قاعدة «الخافت مش على المرتفع» متطبّقة في الكود', () {
      for (final theme in kTarteelThemeSet) {
        final palette = theme.palette;
        // على المرتفع: الثانوي هو المسموح.
        expect(palette.mutedOn(palette.background), palette.mutedText,
            reason: theme.id);
        expect(() => palette.mutedOn(palette.raisedSurface),
            throwsA(isA<AssertionError>()),
            reason: '${theme.id}: الخافت على المرتفع لازم يُرفض');
      }
    });

    test('المعرّفات نص مش ترتيب، والقديمة بتتحوّل للجديدة', () {
      expect(kTarteelThemeSet.map((t) => t.id).toList(),
          <String>['mihrab_night', 'parchment', 'nile', 'abbasid']);
      expect(tarteelThemeById('mihrab').id, 'mihrab_night');
      expect(tarteelThemeById('waraq').id, 'parchment');
      expect(tarteelThemeById('nili').id, 'nile');
      expect(tarteelThemeById('abbasi').id, 'abbasid');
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
      expect(provider.spec.id, 'mihrab_night');

      await provider.selectTheme('abbasid');
      expect(provider.spec.id, 'abbasid');

      final again = ThemeProvider();
      await again.init();
      expect(again.spec.id, 'abbasid');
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
    testWidgets(
        'المقاسات: ٦٢ ارتفاع، ٢٢ زاوية، ١٦ من الجنبين و٢٤ من تحت بلا إيماءات',
        (tester) async {
      await _pumpNav(tester);
      final bar = tester.getRect(find.byKey(TarteelBottomNav.barKey));
      expect(bar.height, 62);
      expect(bar.left, 16);
      expect(bar.right, 390 - 16);
      // §٢٠: الشريط على `max(12, inset) + 12`. الاختبار ده بيبني الشريط في
      // هيكل من غير إيماءات، فالمسافة ٢٤ مش ١٢.
      expect(bar.bottom, 844 - 24);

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

    // ١٧ ديسمبر ٢٠٢٦: القرار اتقلب — كل تبويب بيعرض اسمه دايمًا، والتمييز
    // باللون والخلفية. التست ده كان بيثبت السلوك القديم، فاتقلب مع القرار.
    testWidgets('كل تبويب باسمه، والمختار بس هو اللي بيبقى حبّة ملوّنة',
        (tester) async {
      await _pumpNav(tester, selected: 1);
      // الخمسة أسماؤهم ظاهرة.
      for (final label in <String>[
        'مفضلة',
        'المصحف',
        'المواقيت',
        'القبلة',
        'الإعدادات',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }

      // ١٧ ديسمبر ٢٠٢٦: التخطيط عمودي، فكل الأيقونات نفس المقاس (٢٠) —
      // التمييز بقى باللون والخلفية مش بحجم الأيقونة.
      final active = tester.widget<Icon>(find.byIcon(Icons.menu_book));
      expect(active.size, 20);
      final idle = tester.widget<Icon>(find.byIcon(Icons.explore));
      expect(idle.size, 20);
    });

    testWidgets(
        'الترتيب من اليمين: مفضلة · المصحف · المواقيت · القبلة · الإعدادات',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpNav(tester);
      // بنقيس من مفتاح التبويب مش من عقدة السيمانتكس: العقدة بقت بتغطي
      // الخانة كلها والتحويل بيتحسب، والمفتاح هو اللي بيعطي مركز التبويب.
      double centerX(String label) => tester
          .getCenter(find.byKey(
              _items.firstWhere((TarteelNavItem e) => e.label == label).key))
          .dx;
      expect(centerX('مفضلة') > centerX('المصحف'), isTrue);
      expect(centerX('المصحف') > centerX('المواقيت'), isTrue);
      expect(centerX('المواقيت') > centerX('القبلة'), isTrue);
      expect(centerX('القبلة') > centerX('الإعدادات'), isTrue);
      handle.dispose();
    });

    testWidgets('كل تبويب عقدة سيمانتكس واحدة باسمه وحالته', (tester) async {
      final handle = tester.ensureSemantics();
      // ٢ = المصحف على الترتيب الجديد (مفضلة · مصحف · مواقيت · قبلة · إعدادات).
      await _pumpNav(tester, selected: 1);
      for (final item in _items) {
        expect(find.bySemanticsLabel(item.label), findsOneWidget,
            reason: item.label);
      }
      final selectedNode = tester.getSemantics(find.bySemanticsLabel('المصحف'));
      expect(selectedNode.hasFlag(SemanticsFlag.isSelected), isTrue);
      final otherNode = tester.getSemantics(find.bySemanticsLabel('القبلة'));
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
      // الإعدادات بقت الفهرس ٤ بعد ما المفضلة دخلت أول.
      expect(tapped, <int>[4]);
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
    expect(themeProvider.spec.id, 'abbasid');

    // مفيش سويتش «الوضع الليلي» خلاص: الثيم هو المفتاح الوحيد.
    expect(find.text('الوضع الليلي'), findsNothing);
    handle.dispose();
  });
}
