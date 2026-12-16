// تحميل خطوط التطبيق الحقيقية جوه التيستات.
//
// ليه: `flutter test` لما العيلة مش محمّلة بيستخدم خط احتياطي من النظام،
// وخط النظام بيختلف من ماكينة لماكينة. النتيجة إن نفس الكود بيدي قياس نص
// مختلف على جهازي وعلى رانر الـCI: جولدن `prayer-times.png` فرق ٣٣٩٤٨ بكسل
// على CI وصفر محليًا، ولافتة «القادمة» لفّت سطر على CI (badge.y=371) وما
// لفّتش محليًا (badge.y=265) — لأن اللافتة بخط العناوين وده ماكانش محمّل.
//
// القاعدة: نفس بايتات الـTTF على أي جهاز، ومفيش أي عيلة تسيب للاحتياطي.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// كل عيلة معلنة في `pubspec.yaml` مع ملفاتها.
///
/// Cairo وNotoKufiArabic موجودين في `assets/fonts` لكن **مش معلنين** في
/// pubspec بقصد (خطوط بديلة مش مستخدمة)، فمش داخلين هنا.
const Map<String, List<String>> kAppFontFamilies = <String, List<String>>{
  'IBMPlexSansArabic': <String>['Regular', 'Medium', 'SemiBold'],
  'ReemKufi': <String>['Regular', 'Medium', 'Bold'],
  'Amiri': <String>['Regular', 'Bold'],
};

/// بيحمّل كل عيلة معلنة في التطبيق. آمن يتنادى أكتر من مرة.
Future<void> loadAppFonts() async {
  for (final entry in kAppFontFamilies.entries) {
    final loader = FontLoader(entry.key);
    var added = 0;
    for (final weight in entry.value) {
      final path = 'assets/fonts/${entry.key}-$weight.ttf';
      final file = File(path);
      if (!file.existsSync()) continue;
      final bytes = file.readAsBytesSync();
      loader.addFont(
        Future<ByteData>.value(ByteData.view(bytes.buffer)),
      );
      added++;
    }
    expect(added, greaterThan(0),
        reason: 'مفيش ولا ملف خط اتحمّل للعيلة ${entry.key} — '
            'المسار مش من جذر الحزمة؟');
    await loader.load();
  }
}
