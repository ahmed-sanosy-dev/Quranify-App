// التبويب المختار لازم يعرض اسمه كامل، مش «...المصح».
//
// ١٦ ديسمبر ٢٠٢٦، من صورة الجهاز/الهارنس: الاسم كان متقطع. المقاسات اللي
// طلعت: «المصحف» عند ١١٫٥/٦٠٠ = ٦٩dp، نصيب التبويب في شريط ٣٩٠dp = ٨٩dp،
// والحبّة محتاجة ٦٩ + ١٧ أيقونة + ٥ فاصل + ٢٤ حشو = ١١٥dp. فالحبّة بقت
// مسموح لها تخرج من نصيبها (التبويبات التانية أيقونة بس، ففي فراغ كفاية).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';

void main() {
  testWidgets('التبويب المختار بيعرض اسمه كامل على ٣٩٠', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final theme = kTarteelThemeSet.first;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTarteelTheme(
          palette: theme.palette, brightness: theme.brightness),
      home: Scaffold(
        bottomNavigationBar: TarteelBottomNav(
          selectedIndex: 1,
          onSelected: (_) {},
          items: const [
            TarteelNavItem(
                tab: TarteelTab.prayerTimes,
                icon: Icons.access_time,
                label: 'المواقيت'),
            TarteelNavItem(
                tab: TarteelTab.mushaf, icon: Icons.menu_book, label: 'المصحف'),
            TarteelNavItem(
                tab: TarteelTab.qibla, icon: Icons.explore, label: 'القبلة'),
            TarteelNavItem(
                tab: TarteelTab.settings,
                icon: Icons.settings,
                label: 'الإعدادات'),
          ],
        ),
      ),
    ));
    await tester.pump();

    final label = find.text('المصحف');
    final drawn = tester.getSize(label).width;
    final widget = tester.widget<Text>(label);
    final intrinsic = (TextPainter(
      text: TextSpan(text: 'المصحف', style: widget.style),
      textDirection: TextDirection.rtl,
    )..layout())
        .width;

    expect(drawn, closeTo(intrinsic, 0.5),
        reason:
            'الاسم مرسوم بعرض $drawn من $intrinsic — يعني متقطع بـellipsis');
  });
}
