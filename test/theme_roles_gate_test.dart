// بوابة على أدوار ألوان الثيم: أي دور **مستخدم** في الواجهة لازم يكون
// **معرَّف** في `buildTarteelTheme`.
//
// عيب ١٧ ديسمبر ٢٠٢٦: `surfaceContainerHighest` كان مستخدم في بانر إذن
// الإشعارات ومش معرَّف في الـColorScheme، فـFlutter رجّع القيمة الافتراضية
// (رمادي بنفسجي) — **لون برّه الهوية بلا ما حد ياخد باله**. نفس الحكاية مع
// `onSurfaceVariant` (٩ استخدامات).
//
// الاختبار بيقرا الكود بنفسه: بيستخرج الأدوار المستخدمة من `lib/`،
// والأدوار المعرَّفة من `tarteel_theme.dart`، والفرق لازم يكون فاضي
// (إلا الأدوار المسجّلة تحت بـ`_acceptedDefaults` وسببها مكتوب).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';

/// أدوار مستخدمة وسايبينها على الافتراضي **بقرار مكتوب**.
///
/// `onSurfaceVariant`: ٩ استخدامات كنص ثانوي. القيمة الافتراضية مقروءة،
/// وتغييرها لـ`palette.secondaryText` حرّك ٥ جولدنهات في شاشات مش في نطاق
/// الإصلاح (khatma-create · mushaf-player · reminders ×٢ · asma-allah)، فاتسابت
/// لحد ما تبقى بند لوحده. **اللي مش مسجّل هنا = فشل.**
const Map<String, String> _acceptedDefaults = <String, String>{
  'onSurfaceVariant': 'نص ثانوي — الافتراضي مقروء، وتغييره بيحرّك ٥ شاشات',
};

/// أسماء أدوار `ColorScheme` في Material 3 — قايمة ثابتة من المنصّة، عشان
/// `colors.foo` اللي مش دور لون ما يتحسبش.
const Set<String> _colorSchemeRoles = <String>{
  'primary', 'onPrimary', 'primaryContainer', 'onPrimaryContainer',
  'primaryFixed', 'primaryFixedDim', 'onPrimaryFixed', 'onPrimaryFixedVariant',
  'secondary', 'onSecondary', 'secondaryContainer', 'onSecondaryContainer',
  'secondaryFixed', 'secondaryFixedDim', 'onSecondaryFixed',
  'onSecondaryFixedVariant',
  'tertiary', 'onTertiary', 'tertiaryContainer', 'onTertiaryContainer',
  'tertiaryFixed', 'tertiaryFixedDim', 'onTertiaryFixed',
  'onTertiaryFixedVariant',
  'error', 'onError', 'errorContainer', 'onErrorContainer',
  'surface', 'onSurface', 'surfaceDim', 'surfaceBright',
  'surfaceContainerLowest', 'surfaceContainerLow', 'surfaceContainer',
  'surfaceContainerHigh', 'surfaceContainerHighest', 'onSurfaceVariant',
  'outline', 'outlineVariant',
  'inverseSurface', 'onInverseSurface', 'inversePrimary',
  'shadow', 'scrim', 'surfaceTint',
};

/// الأدوار المعرَّفة صريحًا في `buildTarteelTheme`.
Set<String> _definedRoles() {
  final source = File('lib/themes/tarteel_theme.dart').readAsStringSync();
  final start = source.indexOf('final ColorScheme colorScheme = ColorScheme(');
  expect(start, greaterThanOrEqualTo(0), reason: 'مش لاقي بناء الـColorScheme');
  final end = source.indexOf(');', start);
  final block = source.substring(start, end);
  final roles = <String>{};
  for (final match
      in RegExp(r'^\s{4}([a-zA-Z]+):', multiLine: true).allMatches(block)) {
    roles.add(match.group(1)!);
  }
  return roles;
}

/// الأدوار المستخدمة في `lib/` بصيغة `colorScheme.<role>` أو `colors.<role>`.
Set<String> _usedRoles() {
  final used = <String>{};
  final pattern = RegExp(r'\b(?:colors|colorScheme)\.([a-zA-Z]+)');
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    if (entity.path.contains('/themes/tarteel_theme.dart')) continue;
    for (final match in pattern.allMatches(entity.readAsStringSync())) {
      final role = match.group(1)!;
      if (_colorSchemeRoles.contains(role)) used.add(role);
    }
  }
  return used;
}

void main() {
  test('كل دور لون مستخدم في الواجهة معرَّف في الثيم', () {
    final used = _usedRoles();
    final defined = _definedRoles();
    final missing = used
        .difference(defined)
        .difference(_acceptedDefaults.keys.toSet())
        .toList()
      ..sort();

    // ignore: avoid_print
    print('مستخدم=${used.length} معرَّف=${defined.length} '
        'مسجّل كافتراضي=${_acceptedDefaults.length} ناقص=$missing');

    expect(
      missing,
      isEmpty,
      reason: 'الأدوار دي مستخدمة في الواجهة ومش معرَّفة في buildTarteelTheme، '
          'فبتاخد قيمة Flutter الافتراضية — لون برّه الهوية: $missing',
    );
  });

  test('الأربعة ثيمات بتعرّف نفس الأدوار', () {
    final defined = _definedRoles();
    for (final role in <String>['surfaceContainerHighest', 'onSurface',
        'surface', 'primary', 'onPrimary', 'outline', 'outlineVariant']) {
      expect(defined, contains(role), reason: '$role مش معرَّف');
    }
    // الثيم الواحد بيتبني من نفس الدالة، فالمجموعة واحدة — التأكيد هنا إن
    // الدالة نفسها بتضبط الدور اللي كان ناقص.
    final theme = buildTarteelTheme(
      palette: kDefaultTarteelTheme.palette,
      brightness: kDefaultTarteelTheme.brightness,
    );
    expect(theme.colorScheme.surfaceContainerHighest,
        kDefaultTarteelTheme.palette.raised,
        reason: 'خلفية السطح الأعلى لازم تكون من اللوحة');
  });
}
