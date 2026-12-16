// مجموعة الصفوف: صف واحد مسطّح (٥٢ + قرص ٢٧ + خط ١) جوه حاوية واحدة.
//
// ليه: قبل كده صفحة الإعدادات كانت بتعمل كارت لكل صف (ارتفاع ٥٠ ونصف قطر
// ١٦)، والمواقيت صفوف مسطّحة ٥٢. قرار المراجعة ١٦ ديسمبر: صف واحد في كل
// التطبيق، والتجميع بيجي من الحاوية (`SurfaceGroup`) مش من شكل تاني للصف.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';

void main() {
  testWidgets('المجموعة: صفوف مسطّحة ٥٢، وآخر صف بلا خط', (tester) async {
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
        body: SurfaceGroup(children: [
          SurfaceRow(title: 'الموقع', subtitle: 'رشيد · افتراضي'),
          SurfaceRow(title: 'طريقة الحساب', subtitle: 'رابطة العالم الإسلامي'),
          const SurfaceRow(
              title: 'وقت العصر', subtitle: 'الجمهور', drawDivider: false),
        ]),
      ),
    ));
    await tester.pump();

    // التلات صفوف: ٥٢ + خط، وآخر واحد ٥٢ بلا خط.
    final rows = find.byType(SurfaceRow);
    expect(rows, findsNWidgets(3));
    expect(tester.getSize(rows.at(0)).height,
        SurfaceTokens.rowHeight + SurfaceTokens.hairline);
    expect(tester.getSize(rows.at(2)).height, SurfaceTokens.rowHeight,
        reason: 'آخر صف المفروض بلا خط فاصل');

    // الحاوية واحدة، بنصف قطر المجموعة.
    final group = tester.widget<Container>(find
        .descendant(
            of: find.byType(SurfaceGroup), matching: find.byType(Container))
        .first);
    final decoration = group.decoration! as BoxDecoration;
    expect((decoration.borderRadius! as BorderRadius).topLeft.x,
        SurfaceTokens.radiusGroup);
  });

  test('الصف مالوش حالة تانية: مفيش ارتفاع ٥٠ في الإعدادات', () {
    // الفحص على المصدر: `minHeight: 50` معناه إن صف بكارت رجع، وده اللي
    // القرار شاله (صف واحد ٥٢، والتجميع من الحاوية).
    final source = File('lib/pages/settings_page.dart').readAsStringSync();
    expect(source, isNot(contains('minHeight: 50')));
    expect(source, isNot(contains('minHeight: 48')));
    expect(SurfaceTokens.rowHeight, 52);
  });
}
