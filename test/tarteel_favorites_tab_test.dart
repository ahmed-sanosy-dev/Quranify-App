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
    // لازم سطح ٣٩٠×٨٤٤ فعلي: الافتراضي في التست ٨٠٠×٦٠٠، والسطح الافتراضي
    // بيدي خانة ١٥٣٫٦dp بدل ٧١٫٦ — قياس على سطح غلط = رقم غلط.
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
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

  testWidgets('قياس: الخمسة كلهم بأسماء ظاهرة، وأوسع اسم داخل خانته',
      (tester) async {
    // نصيب التبويب = (٣٩٠ − هامشين ١٦) ÷ ٥
    const double budget = (390 - 32) / 5;
    await pumpNav(tester, 0);
    final items = tarteelNavItems(l10n);
    // الخمسة كلهم بأسماء ظاهرة في نفس اللقطة — مش المختار بس.
    for (final TarteelNavItem item in items) {
      expect(find.text(item.label), findsOneWidget,
          reason: 'اسم «${item.label}» مش ظاهر');
    }
    final widths = <TarteelTab, double>{};
    final itemWidths = <TarteelTab, double>{};
    for (final TarteelNavItem item in items) {
      final box = tester.renderObject<RenderBox>(find.text(item.label));
      widths[item.tab] = box.size.width;
      final pill = find.descendant(
          of: find.byKey(item.key), matching: find.byType(AnimatedContainer));
      itemWidths[item.tab] = tester.getSize(pill.first).width;
      // ignore: avoid_print
      print('MEASURE ${item.tab.name} label_width=${box.size.width.toStringAsFixed(1)}dp '
          'tab_item_width=${itemWidths[item.tab]!.toStringAsFixed(1)}dp '
          'budget=${budget.toStringAsFixed(1)}dp');
    }
    final longest =
        widths.entries.reduce((a, b) => a.value >= b.value ? a : b);
    // ignore: avoid_print
    print('LONGEST ${longest.key.name} label_width=${longest.value.toStringAsFixed(1)}dp '
        'budget=${budget.toStringAsFixed(1)}dp '
        'slack=${(budget - longest.value).toStringAsFixed(1)}dp');
    // الاسم جوه الحبّة بفاصل حقيقي — مش لازق في حدّها (قصّ بصري).
    final bar = tester.getRect(find.byType(TarteelBottomNav));
    for (final TarteelNavItem item in items) {
      final label = tester.getRect(find.text(item.label));
      final pill = tester.getRect(find
          .descendant(
              of: find.byKey(item.key),
              matching: find.byType(AnimatedContainer))
          .first);
      // ignore: avoid_print
      print('FIT ${item.tab.name} label=${label.height.toStringAsFixed(1)}dp '
          'pad_top=${(label.top - pill.top).toStringAsFixed(1)}dp '
          'pad_bottom=${(pill.bottom - label.bottom).toStringAsFixed(1)}dp '
          'bar_pad_bottom=${(bar.bottom - label.bottom).toStringAsFixed(1)}dp');
      expect(label.top - pill.top, greaterThanOrEqualTo(2),
          reason: 'اسم ${item.tab.name} لازق في أعلى الحبّة');
      expect(pill.bottom - label.bottom, greaterThanOrEqualTo(2),
          reason: 'اسم ${item.tab.name} لازق في أسفل الحبّة');
      expect(bar.bottom - label.bottom, greaterThanOrEqualTo(2),
          reason: 'اسم ${item.tab.name} لازق في أسفل الشريط');
    }

    // البوابة: الاسم بيدخل كامل في خانته، والحبّة كمان.
    for (final e in widths.entries) {
      expect(e.value, lessThanOrEqualTo(budget),
          reason: 'اسم ${e.key.name} ${e.value}dp أوسع من ${budget}dp');
      expect(itemWidths[e.key]!, lessThanOrEqualTo(budget),
          reason: 'حبّة ${e.key.name} ${itemWidths[e.key]}dp أوسع من ${budget}dp');
    }
  });

  testWidgets('التمييز باللون والخلفية مش بوجود الكلمة', (tester) async {
    await pumpNav(tester, 2);
    final items = tarteelNavItems(l10n);
    // كل الأسماء موجودة في الشجرة النصية.
    for (final TarteelNavItem item in items) {
      expect(find.text(item.label), findsOneWidget);
    }
    // المختار بس عنده خلفية غسيل — نقيس اللون.
    Color? pillColor(TarteelTab tab) {
      final container = tester.widget<AnimatedContainer>(find
          .descendant(
              of: find.byKey(items.firstWhere((e) => e.tab == tab).key),
              matching: find.byType(AnimatedContainer))
          .first);
      return (container.decoration as BoxDecoration?)?.color;
    }

    final selected = pillColor(TarteelTab.prayerTimes);
    final other = pillColor(TarteelTab.mushaf);
    expect(selected, isNotNull);
    expect(other, isNot(equals(selected)),
        reason: 'المختار وغير المختار بنفس الخلفية');
  });
}
