// لغة الأسطح: المقاسات اللي التصميم حددها، مقاسة من الشجرة مش من الكود.
//
// الفايدة: لو حد غيّر رقم في المكوّن، الاختبار بيقول أي رقم اتغيّر، بدل ما
// الشاشة تبان «مش مظبوطة» على جهاز بعد أسبوع.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_shadow.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

Future<void> pumpIn(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final theme = kTarteelThemeSet.first;
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme:
        buildTarteelTheme(palette: theme.palette, brightness: theme.brightness),
    home: Scaffold(body: child),
  ));
  await tester.pump();
}

void main() {
  testWidgets('رأس الصفحة: ١٩/٧٠٠ وسطر ١١ خافت', (tester) async {
    await pumpIn(
      tester,
      const SurfacePageHeader(title: 'السور', subtitle: '١١٤ سورة'),
    );
    final title = tester.widget<Text>(find.text('السور'));
    final sub = tester.widget<Text>(find.text('١١٤ سورة'));
    expect(title.style?.fontSize, SurfaceTokens.pageTitleSize);
    expect(title.style?.fontWeight, FontWeight.w700);
    expect(sub.style?.fontSize, SurfaceTokens.pageSubtitleSize);
  });

  testWidgets('الصف: ٥٢ ارتفاع وقرص ٢٧ وخط فاصل ١', (tester) async {
    await pumpIn(
      tester,
      SurfaceRow(
        title: 'الفاتحة',
        subtitle: 'مكية · ٧ آيات',
        leading: const Text('١'),
      ),
    );
    final rowSize = tester.getSize(find
        .ancestor(of: find.text('الفاتحة'), matching: find.byType(SizedBox))
        .first);
    expect(rowSize.height, SurfaceTokens.rowHeight,
        reason: 'ارتفاع الصف اتغيّر');

    // القرص: أول Container دائري جوه الصف.
    final disc = tester
        .widgetList<Container>(find.byType(Container))
        .firstWhere(
            (c) => (c.decoration as BoxDecoration?)?.shape == BoxShape.circle);
    expect(tester.getSize(find.byWidget(disc)).width, SurfaceTokens.rowDisc);
    expect(tester.getSize(find.byWidget(disc)).height, SurfaceTokens.rowDisc);

    // الخط الفاصل: ارتفاعه ١.
    final divider = tester
        .widgetList<Container>(find.byType(Container))
        .firstWhere((c) =>
            c.constraints?.maxHeight == SurfaceTokens.hairline ||
            (c.color != null &&
                tester.getSize(find.byWidget(c)).height ==
                    SurfaceTokens.hairline));
    expect(
        tester.getSize(find.byWidget(divider)).height, SurfaceTokens.hairline);
  });

  testWidgets('الكارت: نصف قطر ١٦ وظل من المعادلة', (tester) async {
    // ١٦ ديسمبر ٢٠٢٦: ١٨ اتشال من التطبيق. الحاوية جوّه الصفحة = ١٦،
    // والعائم فوق المحتوى = ٢٠، وشريط التنقل = ٢٢. والظل بقى محسوب من
    // سطوع خلفية الثيم مش رقم مكتوب.
    await pumpIn(
      tester,
      const SurfaceCard(child: SizedBox(height: 40, width: 100)),
    );
    final box = tester.widget<Container>(find.byType(Container).first);
    final decoration = box.decoration! as BoxDecoration;
    expect((decoration.borderRadius! as BorderRadius).topLeft.x,
        SurfaceTokens.radiusContent);
    expect(SurfaceTokens.radiusContent, 16);
    expect(decoration.boxShadow, isNotNull);
    final ctx = tester.element(find.byType(SurfaceCard));
    // الحبر أسود: الظل بيعتّم، و أبيض على الغامق كان بيعمل هالة.
    final expected = TarteelShadow.of(
        ctx.tarteelPalette.background, TarteelShadowX.shadowInk);
    expect(decoration.boxShadow!.first.blurRadius, expected.blurRadius);
    expect(decoration.boxShadow!.first.offset, expected.offset);
    expect(decoration.boxShadow!.first.color, expected.color);
  });

  testWidgets('رأس القسم في الإعدادات من نفس القطعة', (tester) async {
    // ١٦ ديسمبر ٢٠٢٦: «الثيم» و«الأذان» و«القراءة» كانوا ١٤/٧٠٠ بخط
    // العناوين — بينافسوا عنوان الصفحة. بقوا SurfaceSectionHeader.
    final source = File('lib/pages/settings_page.dart').readAsStringSync();
    expect(source, contains('SurfaceSectionHeader(title: title)'),
        reason: 'رأس القسم في الإعدادات مش من لغة الأسطح');
    expect(
        source,
        isNot(
            contains('fontSize: 14,\n          fontWeight: FontWeight.w700')));
  });

  testWidgets('رأس القسم: ١١/٧٠٠ (مفيش عربي تحت ١١)', (tester) async {
    await pumpIn(tester, const SurfaceSectionHeader(title: 'القراءة'));
    final text = tester.widget<Text>(find.text('القراءة'));
    expect(text.style?.fontSize, SurfaceTokens.sectionHeaderSize);
    expect(text.style?.fontWeight, FontWeight.w700);
  });

  testWidgets('الحالات التلاتة في نفس الصندوق ١٦٨ — القائمة ما بتزقّش الشاشة',
      (tester) async {
    await pumpIn(
        tester,
        Builder(
          builder: (context) => Column(children: [
            SurfaceStateBox.emptyFavorites(context),
          ]),
        ));
    final emptyHeight = tester.getSize(find.byType(SurfaceStateBox)).height;

    await pumpIn(
        tester,
        Builder(
          builder: (context) => Column(children: [
            SurfaceStateBox.loading(context),
          ]),
        ));
    final loadingHeight = tester.getSize(find.byType(SurfaceStateBox)).height;

    await pumpIn(
        tester,
        Builder(
          builder: (context) => Column(children: [
            SurfaceStateBox.error(context, onRetry: () {}),
          ]),
        ));
    final errorHeight = tester.getSize(find.byType(SurfaceStateBox)).height;

    expect(emptyHeight, SurfaceTokens.stateBoxHeight);
    expect(loadingHeight, emptyHeight,
        reason: 'حالة التحميل بارتفاع مختلف — القائمة هتزقّ الشاشة لما توصل');
    expect(errorHeight, emptyHeight,
        reason: 'الزرار كبّر صندوق الخطأ — لازم يقعد جوّه الصندوق');
  });

  testWidgets('حالة التحميل سبينر مش ساعة', (tester) async {
    await pumpIn(
        tester,
        Builder(
          builder: (context) => SurfaceStateBox.loading(context),
        ));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(Icons.access_time), findsNothing);
  });

  testWidgets('نصوص الحالات من التصميم النهائي', (tester) async {
    await pumpIn(
        tester,
        Builder(
          builder: (context) => SurfaceStateBox.emptyFavorites(context),
        ));
    expect(find.text('لا توجد سور في المفضلة'), findsOneWidget);
    expect(find.text('اسحب السورة يمينًا ثم اختر «مفضلة»'), findsOneWidget);
    // الطويلة اتشالت من لغة الأسطح خلاص: مش بتضيف مفضلة.
    expect(find.textContaining('مطول'), findsNothing);

    await pumpIn(
        tester,
        Builder(
          builder: (context) => SurfaceStateBox.error(context, onRetry: () {}),
        ));
    expect(find.text('تعذّر تجهيز قائمة السور'), findsOneWidget);
    expect(find.text('لم نستطع قراءة فهرس السور المضمَّن في التطبيق.'),
        findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    // مفيش كلمة «خدمة»: القائمة جوه التطبيق.
    expect(find.textContaining('الخدمة'), findsNothing);
  });
}
