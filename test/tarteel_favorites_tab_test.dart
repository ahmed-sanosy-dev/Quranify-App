import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/l10n/app_localizations_ar.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

import 'support/app_fonts.dart';

/// ١٧ ديسمبر ٢٠٢٦ — تبويب المفضلة رجع أول (index 0) بقرار أحمد.
///
/// الاختبار ده بيفشل على الكود اللي قبله في تلات حالات:
/// ١) عدد التبويبات ٤ بدل ٥.
/// ٢) التبويب الأول مش المفضلة.
/// ٣) لافتة أي تبويب أوسع من نصيبه من الشريط.
void main() {
  final l10n = AppLocalizationsAr();

  setUpAll(loadAppFonts);

  Future<void> pumpNav(WidgetTester tester, int selected) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTarteelTheme(
          palette: TarteelTokens.dark, brightness: Brightness.dark),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: const <Locale>[Locale('ar')],
      locale: const Locale('ar'),
      home: MediaQuery(
        data: const MediaQueryData(
            size: Size(390, 844), textScaler: TextScaler.noScaling),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: TarteelBottomNav(
              items: tarteelNavItems(l10n),
              selectedIndex: selected,
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'خمسة تبويبات بالترتيب من اليمين: مفضلة · المصحف · المواقيت · القبلة · الإعدادات',
      (tester) async {
    await pumpNav(tester, 0);
    final items = tarteelNavItems(l10n);
    expect(items.length, 5);
    expect(items.map((TarteelNavItem e) => e.tab).toList(), <TarteelTab>[
      TarteelTab.favorites,
      TarteelTab.mushaf,
      TarteelTab.prayerTimes,
      TarteelTab.qibla,
      TarteelTab.settings,
    ]);
    // RTL: الأول على اليمين ⇒ أعلى dx.
    final xs = <double>[
      for (final TarteelNavItem e in items)
        tester.getCenter(find.byKey(e.key)).dx,
    ];
    for (int i = 1; i < xs.length; i++) {
      expect(xs[i], lessThan(xs[i - 1]),
          reason: 'التبويب $i مش شمال اللي قبله');
    }
  });

  testWidgets('أيقونة المفضلة نفس أيقونة رأس شاشة السور', (tester) async {
    await pumpNav(tester, 0);
    final fav = tarteelNavItems(l10n)
        .firstWhere((TarteelNavItem e) => e.tab == TarteelTab.favorites);
    expect(fav.icon, Icons.favorite_border);
  });

  testWidgets('قياس: عرض لافتة كل تبويب من الـRenderBox مقابل نصيبه',
      (tester) async {
    // نصيب التبويب = (٣٩٠ − هامشين ١٦) ÷ ٥
    const double budget = (390 - 32) / 5;
    final widths = <TarteelTab, double>{};
    final itemWidths = <TarteelTab, double>{};
    for (final TarteelNavItem item in tarteelNavItems(l10n)) {
      await pumpNav(tester, item.tab.index);
      final finder = find.text(item.label);
      expect(finder, findsOneWidget, reason: 'لافتة «${item.label}» مش ظاهرة');
      final box = tester.renderObject<RenderBox>(finder);
      widths[item.tab] = box.size.width;
      // ١٧ ديسمبر: المقياس اللي بيتقص فعلًا هو **عنصر التبويب كامل**
      // (أيقونة + حشوة + لافتة)، مش اللافتة لوحدها. لافتة داخلة وحشوة
      // كاسرة = الشريط بيتقص ومحدش واخد باله.
      // الحبّة المختارة هي اللي بتخرج من نصيبها بالتصميم (OverflowBox)،
      // فالمقياس اللي يهم هو عرضها الفعلي — ده اللي بيتصادم مع جارها.
      final pill = find.descendant(
          of: find.byKey(item.key), matching: find.byType(AnimatedContainer));
      final itemWidth = tester.getSize(pill.first).width;
      itemWidths[item.tab] = itemWidth;
      // ignore: avoid_print
      print(
          'MEASURE ${item.tab.name} label_width=${box.size.width.toStringAsFixed(1)}dp '
          'tab_item_width=${itemWidth.toStringAsFixed(1)}dp budget=${budget.toStringAsFixed(1)}dp');
    }
    final widestItem =
        itemWidths.entries.reduce((a, b) => a.value >= b.value ? a : b);
    // ignore: avoid_print
    print(
        'WIDEST_ITEM ${widestItem.key.name} tab_item_width=${widestItem.value.toStringAsFixed(1)}dp '
        'budget=${budget.toStringAsFixed(1)}dp slack=${(budget - widestItem.value).toStringAsFixed(1)}dp');
    // الحبّة بتخرج من نصيبها بالتصميم (OverflowBox)، فالبوابة مش
    // «الحبّة ≤ النصيب» — البوابة إنها **متلمسش أيقونة جارها** ومفيش قص.
    final items = tarteelNavItems(l10n);
    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      await pumpNav(tester, i);
      final pill = tester.getRect(find
          .descendant(
              of: find.byKey(item.key),
              matching: find.byType(AnimatedContainer))
          .first);
      double? nearest;
      for (int j = 0; j < items.length; j++) {
        if (j == i) continue;
        final icon = tester.getRect(find
            .descendant(
                of: find.byKey(items[j].key), matching: find.byType(Icon))
            .first);
        final double gap = icon.left >= pill.right
            ? icon.left - pill.right
            : (pill.left >= icon.right ? pill.left - icon.right : -1);
        if (nearest == null || gap < nearest) nearest = gap;
      }
      // ignore: avoid_print
      print(
          'COLLISION ${item.tab.name} pill=${pill.width.toStringAsFixed(1)}dp '
          'nearest_icon_gap=${nearest!.toStringAsFixed(1)}dp');
      expect(nearest, greaterThanOrEqualTo(0),
          reason: 'حبّة ${item.tab.name} داخلة على أيقونة جارها');
    }
    final longest = widths.entries.reduce((a, b) => a.value >= b.value ? a : b);
    // ignore: avoid_print
    print('LONGEST ${longest.key.name} ${longest.value.toStringAsFixed(1)}dp '
        'budget ${budget.toStringAsFixed(1)}dp slack=${(budget - longest.value).toStringAsFixed(1)}dp');
    for (final e in widths.entries) {
      expect(e.value, lessThanOrEqualTo(budget),
          reason: 'لافتة ${e.key.name} ${e.value}dp أوسع من ${budget}dp');
    }
  });
}
