// شريط التنقل السفلي — تعريف واحد قانوني (§٢٠، ١٦ ديسمبر ٢٠٢٦):
// أربعة تبويبات من اليمين: المواقيت (ساعة) · المصحف (كتاب) · القبلة (بوصلة) ·
// الإعدادات (ترس). المختار بس هو اللي بياخد لافتة، والباقي أيقونات ٢٢dp بلون
// text.muted. الشريط ١٦dp من الجنبين، ٦٢dp ارتفاعًا، ٢٢dp نصف قطر، وعلى
// ٣٦dp فوق منطقة الإيماءات.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppLocalizations l10n;

  setUpAll(() async {
    l10n = await AppLocalizations.delegate.load(const Locale('ar'));
  });

  List<TarteelNavItem> items() => <TarteelNavItem>[
        TarteelNavItem(icon: Icons.access_time, label: l10n.tabPrayerTimes),
        TarteelNavItem(icon: Icons.menu_book, label: l10n.tabMushaf),
        TarteelNavItem(icon: Icons.explore, label: l10n.tabQibla),
        TarteelNavItem(icon: Icons.settings, label: l10n.tabSettings),
      ];

  Widget host(Widget child, {double bottomInset = 24}) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
            palette: TarteelTokens.dark, brightness: Brightness.dark),
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            viewPadding: EdgeInsets.only(bottom: bottomInset),
            padding: EdgeInsets.only(bottom: bottomInset),
          ),
          child: Scaffold(body: child),
        ),
      );

  testWidgets('أربعة تبويبات بالترتيب من اليمين', (tester) async {
    await tester.pumpWidget(host(TarteelBottomNav(
      items: items(),
      selectedIndex: 0,
      onSelected: (_) {},
    )));

    final icons = <IconData>[
      Icons.access_time,
      Icons.menu_book,
      Icons.explore,
      Icons.settings,
    ];
    for (final icon in icons) {
      expect(find.byIcon(icon), findsOneWidget, reason: '$icon');
    }
    // RTL: أول تبويب على اليمين.
    final first = tester.getCenter(find.byIcon(Icons.access_time)).dx;
    final last = tester.getCenter(find.byIcon(Icons.settings)).dx;
    expect(first, greaterThan(last));
  });

  testWidgets('المختار بس اللي بياخد لافتة', (tester) async {
    await tester.pumpWidget(host(TarteelBottomNav(
      items: items(),
      selectedIndex: 1,
      onSelected: (_) {},
    )));
    expect(find.text(l10n.tabMushaf), findsOneWidget);
    expect(find.text(l10n.tabPrayerTimes), findsNothing);
    expect(find.text(l10n.tabQibla), findsNothing);
    expect(find.text(l10n.tabSettings), findsNothing);
  });

  testWidgets('التبويب المختار: غسيل بدون حدّ — حدّ واحد في التركيب',
      (tester) async {
    // ١٦ ديسمبر ٢٠٢٦: كان للحبّة حدّ `accent @ 22%` فوق حدّ الشريط، فأصغر عنصر
    // في التركيب شايل أغمق حدّ — بيتقرا «زرار جوّه شريط» مش «تبويب مختار».
    // حدّ واحد في التركيب، وهو حدّ الشريط. الاختيار = تعبئة + لون التمييز +
    // عرض أكبر.
    await tester.pumpWidget(host(TarteelBottomNav(
      items: items(),
      selectedIndex: 1,
      onSelected: (_) {},
    )));

    final pills = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.color != null && d.color!.a > 0)
        .toList();
    expect(pills.length, 1, reason: 'مفيش حبّة واحدة للتبويب المختار');

    final pill = pills.single;
    expect(pill.border, isNull,
        reason: 'الحبّة لسه فيها حدّ — المفروض حدّ واحد في التركيب');
    expect(pill.color, isNotNull);
    expect(pill.color!.a, greaterThan(0),
        reason: 'الحبّة بقت من غير حدّ ومن غير تعبئة — الاختيار مش هيبان');
  });

  testWidgets('الشريط ٦٢dp وعلى ٣٦dp فوق منطقة الإيماءات', (tester) async {
    await tester.pumpWidget(host(TarteelBottomNav(
      items: items(),
      selectedIndex: 0,
      onSelected: (_) {},
    )));
    final nav = tester.getRect(find.byType(TarteelBottomNav));
    final bar = tester.getRect(find.byKey(TarteelBottomNav.barKey));
    expect(bar.height, TarteelBottomNav.barHeight);
    expect(bar.left, TarteelBottomNav.sideMargin);
    // ٢٤ إيماءة + ١٢ = ٣٦dp من تحت الشريط لنهاية الودجت.
    expect(nav.bottom - bar.bottom, 36);
  });

  testWidgets('جهاز بلا إيماءات: الشريط مابيلزقش في الحرف', (tester) async {
    await tester.pumpWidget(host(
      TarteelBottomNav(
        items: items(),
        selectedIndex: 0,
        onSelected: (_) {},
      ),
      bottomInset: 0,
    ));
    final nav = tester.getRect(find.byType(TarteelBottomNav));
    final bar = tester.getRect(find.byKey(TarteelBottomNav.barKey));
    // بلا إيماءات: ١٢ + ١٢ = ٢٤ مش ١٢.
    expect(nav.bottom - bar.bottom, 24);
  });

  testWidgets('مسافة آخر صف بتتحسب من الشريط مش رقم مكتوب', (tester) async {
    late double padding;
    await tester.pumpWidget(host(Builder(builder: (context) {
      padding = TarteelNavGeometry.contentBottomPadding(context);
      return const SizedBox();
    })));
    // ٢٤ إيماءة + ١٢ + ٦٢
    expect(padding, 98);
  });

  test('اللوحة بتفرّق بين text.muted وtext.secondary', () {
    const palette = TarteelPalette(
      background: Color(0xFF000000),
      surface: Color(0xFF111111),
      text: Color(0xFFEEEEEE),
      secondaryText: Color(0xFF9BB0AA),
      mutedText: Color(0xFF809A92),
      accent: Color(0xFF2FD8A8),
      danger: Color(0xFFE05252),
    );
    expect(palette.mutedText, isNotNull);
    expect(palette.mutedText, isNot(palette.secondaryText));
  });
}
