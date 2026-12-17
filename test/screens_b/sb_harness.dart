// أدوات مشتركة لتستات شاشات «B»: الخطوط الحقيقية، مقاس ٣٩٠×٨٤٤، وقواعد
// الفحص (أرقام عربية-هندية · مساحة لمس ٤٨).
//
// الخطوط بتتحمّل من `assets/fonts` بنفس بايتات التطبيق: جولدن بخط النظام
// بيقيس حاجة تانية غير اللي المستخدم بيشوفها.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';

import '../support/app_fonts.dart';

/// المقاس المعتمد لكل الشاشات: ٣٩٠×٨٤٤ منطقي.
const Size kSbLogical = Size(390, 844);

/// أقل مساحة لمس مسموحة.
const double kSbTap = 48;

/// مسار خط أيقونات Flutter (MaterialIcons) من SDK اللي بيشغّل التست.
String? resolveSbIconFont() {
  const String leaf = 'artifacts/material_fonts/MaterialIcons-Regular.otf';
  final String? root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && File('$root/bin/cache/$leaf').existsSync()) {
    return '$root/bin/cache/$leaf';
  }
  Directory dir = File(Platform.resolvedExecutable).parent;
  for (int i = 0; i < 8; i++) {
    for (final String candidate in <String>[
      '${dir.path}/bin/cache/$leaf',
      '${dir.path}/cache/$leaf',
    ]) {
      if (File(candidate).existsSync()) return candidate;
    }
    if (dir.parent.path == dir.path) break;
    dir = dir.parent;
  }
  return null;
}

/// بيحمّل خطوط التطبيق المعلنة (IBM Plex Sans Arabic · Amiri) وخط الأيقونات.
Future<void> loadSbFonts() async {
  await loadAppFonts();
  final String? icons = resolveSbIconFont();
  if (icons == null) {
    fail('مالقيتش MaterialIcons-Regular.otf — الأيقونات هتطلع مربعات في '
        'الجولدن. شغّل من Flutter SDK بيحط FLUTTER_ROOT.');
  }
  final FontLoader loader = FontLoader('MaterialIcons')
    ..addFont(File(icons).readAsBytes().then(
          (Uint8List bytes) => ByteData.view(bytes.buffer),
        ));
  await loader.load();
}

/// الشاشة جوه تطبيق حقيقي: نفس الثيم الافتراضي ونفس لغة الواجهة.
Widget sbHost(Widget child, {TarteelThemeSpec? spec}) {
  final TarteelThemeSpec theme = spec ?? kDefaultTarteelTheme;
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('ar'),
    theme: buildTarteelTheme(
      palette: theme.palette,
      brightness: theme.brightness,
    ),
    home: child,
  );
}

/// يثبّت المقاس والكثافة (٣× ⇒ الجولدن ١١٧٠×٢٥٣٢).
void sizeSb(WidgetTester tester) {
  tester.view.physicalSize = kSbLogical * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// بيسيب الإطارات تخلص (بدون `pumpAndSettle` لأنه بيعلّق مع مؤشرات التحميل).
Future<void> settleSb(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

final RegExp _latinDigit = RegExp(r'[0-9]');

/// كل نص ظاهر فيه رقم لاتيني — القاعدة: صفر.
///
/// بيمشي على `Text` كلها (بما فيها اللي جوه أزرار) ويستثني اللي جوه
/// `Semantics` مش — النص اللي بيتقرا بالعين أو بقارئ الشاشة لازم يكون عربي.
/// نصوص فيها أرقام لاتينية.
///
/// `except` للإعفاءات **المُسمّاة**: اسم مستودع زي `fawazahmed0/hadith-api`
/// أو نسخة ترخيص زي `Public Domain Mark 1.0` مش رقم بيعدّه المستخدم — ده
/// معرّف. القاعدة (كل رقم بيتعدّ عربي-هندي) بتفضل شغالة على كل حاجة تانية،
/// والإعفاء لازم يكون بنصه بالحرف عشان ما يتوسّعش بالغلط.
List<String> latinDigitTexts(
  WidgetTester tester, {
  Set<String> except = const <String>{},
}) {
  final List<String> bad = <String>[];
  for (final Element element in find.byType(Text).evaluate()) {
    final Text text = element.widget as Text;
    final String? data = text.data ?? text.textSpan?.toPlainText();
    if (data == null) continue;
    if (except.contains(data)) continue;
    if (_latinDigit.hasMatch(data)) bad.add(data);
  }
  return bad;
}

/// كل أهداف اللمس اللي أصغر من ٤٨×٤٨ في أي اتجاه.
///
/// بيقيس الودجت اللي بيمسك اللمس فعليًا (`InkWell` · `InkResponse` ·
/// `GestureDetector` · الأزرار)، لأن ده اللي الإصبع بيلمسه.
List<String> smallTapTargets(WidgetTester tester) {
  final List<String> bad = <String>[];
  final Finder finder = find.byWidgetPredicate(
    (Widget widget) =>
        widget is InkWell ||
        widget is InkResponse ||
        widget is GestureDetector ||
        widget is TextButton ||
        widget is FilledButton ||
        widget is OutlinedButton ||
        widget is IconButton,
  );
  final int count = finder.evaluate().length;
  for (int i = 0; i < count; i++) {
    final Finder one = finder.at(i);
    if (one.evaluate().isEmpty) continue;
    final Size size = tester.getSize(one);
    if (size.width + 0.01 < kSbTap || size.height + 0.01 < kSbTap) {
      bad.add('${one.evaluate().first.widget.runtimeType} '
          '${size.width.toStringAsFixed(1)}×${size.height.toStringAsFixed(1)}');
    }
  }
  return bad;
}
