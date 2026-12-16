// حارس: مجموعة الجولدنز تصوّر الثيم الافتراضي اللي التطبيق بيشحنه.
//
// ١٦ ديسمبر ٢٠٢٦: المجموعة كانت بتصوّر `TarteelTokens.dark` (لوحة «ليلي»
// القديمة) بينما الافتراضي «ليلة المحراب». ٣٣ جولدن كانوا بيثبّتوا ثيم
// غير اللي المستخدم الجديد بيشوفه، وأي إصلاح في الثيم ما كانش بيوصلهم.
// التست ده بيفشل لو حد رجّع لوحة مكتوبة بدل المصدر الوحيد.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/themes/app_themes.dart';

import 'shots/shots_test.dart' as shots;

void main() {
  test('المجموعة بتصوّر kDefaultTarteelTheme بالذات', () {
    expect(identical(shots.shotsTheme, kDefaultTarteelTheme), isTrue,
        reason: 'المصدر الوحيد المسموح: kDefaultTarteelTheme');
  });

  test('ملف المجموعة مفيهوش لوحة مكتوبة', () {
    // الكود بلا تعليقات: التعليق ممكن يذكر الاسم القديم للشرح، والفحص
    // بيتحقق من الكود اللي بيتبني مش من النص اللي بيشرح.
    final source = File('test/shots/shots_test.dart')
        .readAsLinesSync()
        .where((line) => !line.trimLeft().startsWith('//'))
        .join('\n');
    expect(source.contains('kDefaultTarteelTheme'), isTrue,
        reason: 'لازم يمرّر الثيم الافتراضي صراحة');
    for (final legacy in <String>[
      'TarteelTokens.dark',
      'TarteelTokens.light',
    ]) {
      expect(source.contains(legacy), isFalse,
          reason: 'لوحة مكتوبة ($legacy) مش مسموحة في مجموعة الجولدنز');
    }
  });
}
