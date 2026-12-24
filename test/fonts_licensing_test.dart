// خطوط التطبيق: المعلن في pubspec له ملف وترخيص، والخطوط المؤجلة ما تدخلش.
//
// Amiri خط نص القرآن فلازم يتضمّن. Cairo وNoto Kufi خطوط واجهة بديلة لخطوط
// موجودة، فمش بيتحطوا في الـAPK قبل ما اتجاه التصميم الجديد يتوافق عليه.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/screens_b/licenses_screen.dart';

void main() {
  final pubspec = File('pubspec.yaml').readAsStringSync();

  /// أسماء الملفات المعلنة تحت `family: <name>`.
  List<String> assetsOf(String family) {
    final start = pubspec.indexOf('family: $family');
    if (start < 0) return <String>[];
    final next = pubspec.indexOf('- family:', start + 1);
    final block = pubspec.substring(start, next < 0 ? pubspec.length : next);
    return RegExp(r'asset:\s*(\S+)')
        .allMatches(block)
        .map((m) => m.group(1)!)
        .toList();
  }

  test('Amiri معلن، وملفاته وترخيصه موجودين', () {
    final assets = assetsOf('Amiri');
    expect(assets, isNotEmpty, reason: 'Amiri مش معلن في pubspec');
    for (final asset in assets) {
      expect(File(asset).existsSync(), isTrue, reason: '$asset مش موجود');
      expect(File(asset).lengthSync(), greaterThan(50000),
          reason: '$asset صغير بشكل مش منطقي');
    }
    expect(File('assets/fonts/OFL-Amiri.txt').existsSync(), isTrue);
    final license = File('assets/fonts/OFL-Amiri.txt').readAsStringSync();
    expect(license.contains('SIL OPEN FONT LICENSE'), isTrue);
  });

  test('Cairo وNoto Kufi مش معلنين (مؤجلين لحد ما التصميم يتوافق عليه)', () {
    expect(assetsOf('Cairo'), isEmpty);
    expect(assetsOf('NotoKufiArabic'), isEmpty);
  });

  testWidgets('«التراخيص والإسناد» بتذكر الخطوط وترخيصها', (tester) async {
    // الصفحة طويلة: نكبّر الفيو عشان `ListView` يبني قسم الخطوط.
    tester.view.physicalSize = const Size(600, 30000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      home: const LicensesScreenB(),
    ));
    await tester.pump();
    expect(find.text('خطوط التطبيق'), findsOneWidget);
    // الترخيص بيتكرر: مرة في كارت المصدر ومرة في نص الإسناد — الاتنين صح.
    expect(find.textContaining('SIL Open Font License 1.1'), findsWidgets);
    expect(find.textContaining('Amiri'), findsWidgets);
  });

  test('ملفاتهم وتراخيصهم محفوظة في الريبو للمراجعة', () {
    for (final path in <String>[
      'assets/fonts/Cairo[slnt,wght].ttf',
      'assets/fonts/NotoKufiArabic[wght].ttf',
      'assets/fonts/OFL-Cairo.txt',
      'assets/fonts/OFL-NotoKufiArabic.txt',
    ]) {
      expect(File(path).existsSync(), isTrue, reason: '$path مش موجود');
    }
  });
}
