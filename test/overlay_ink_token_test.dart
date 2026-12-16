// توكن التراكب الواحد: `overlayInk` أبيض على الغامق وحبر #16211D على الفاتح،
// و`hair` و`chip` بيتولدوا منه — فثيم فاتح مستحيل يورّث فواصل بيضاء مش
// بتتشاف، وثيم خامس جديد بياخد السلوك ده تلقائيًا.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';

void main() {
  testWidgets('الغامق: التوكن أبيض وhair ٧٪ وchip ٤٪', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: Builder(builder: (context) {
        expect(context.overlayInk, const Color(0xFFFFFFFF));
        expect(context.hair.a, closeTo(0.07, 0.001));
        expect(context.chip.a, closeTo(0.04, 0.001));
        // الاتنين من نفس اللون، الشفافية بس هي اللي بتفرق.
        expect(context.hair.r, context.overlayInk.r);
        expect(context.chip.r, context.overlayInk.r);
        return const SizedBox.shrink();
      }),
    ));
  });

  testWidgets('الفاتح: التوكن حبر #16211D مش أبيض', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.light),
      home: Builder(builder: (context) {
        expect(context.overlayInk, const Color(0xFF16211D));
        expect(context.hair.a, closeTo(0.07, 0.001));
        expect(context.chip.a, closeTo(0.04, 0.001));
        return const SizedBox.shrink();
      }),
    ));
  });

  test('كل الثيمات الأربعة بتحل للتوكن الصح حسب سطوعها', () {
    for (final theme in kTarteelThemeSet) {
      if (theme.isDark) {
        expect(theme.palette.background.computeLuminance(), lessThan(0.2),
            reason: '${theme.nameAr}: غامق فعلًا');
      } else {
        expect(theme.palette.background.computeLuminance(), greaterThan(0.6),
            reason: '${theme.nameAr}: فاتح فعلًا');
      }
    }
  });

  test('الفاصل في بطاقة الآية من التوكن مش من dividerColor', () {
    final card =
        File('lib/components/verse_options_card.dart').readAsStringSync();
    expect(card.contains('context.hair'), isTrue);
    expect(card.contains('Theme.of(context).dividerColor'), isFalse);
    final settings = File('lib/pages/settings_page.dart').readAsStringSync();
    expect(settings.contains('border: Border.all(color: context.hair)'), isTrue,
        reason: 'حاوية الإعدادات = surface بحد hair');
  });
}
