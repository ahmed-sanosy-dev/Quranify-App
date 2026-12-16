// مفيش حاجة في المشروع بتقرا أو بتكتب في مسار مطلق بره المشروع.
//
// ١٦ ديسمبر ٢٠٢٦ — تلات مرات في يوم واحد، نفس العيب:
//   · `gen_5923.py` بيقرا `/downloads/59-23-2c425b9d.json`
//   · `gen_surahs.py` بيقرا `/tmp/surahs.json`
//   · `shot()` في `shots_test.dart` بيكتب في `/downloads/shots/`
// التلاتة عدّوا على جهاز واحد وفشلوا على أي جهاز تاني (الأخير طلّع
// `Permission denied` على CI أول ما مجموعة الصور اشتغلت).
//
// المسار المطلق في مشروع بيتبني على جهاز تاني عيب مش إعداد.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// جذور مسارات موجودة على جهاز واحد بس — أي ذكر ليها فشل.
const List<String> _machineRoots = <String>[
  '/downloads',
  '/home/',
  '/Users/',
  '/opt/',
  '/mnt/',
  '/private/',
  '/sdcard/',
  '/storage/',
  '/root/',
];

/// `/tmp` مسموح مؤقتًا: موجود على Linux CI، لكن القاعدة تقول
/// `Directory.systemTemp`. بيتطبع في اللوج كدين تقني مش بيفشل البناء.
const List<String> _discouragedRoots = <String>['/tmp/'];

/// دين معروف: ٥ ملفات لسه فيها مسار خط الأيقونات الخاص بجهاز واحد
/// (`/home/sandbox/dev/flutter/...`). نفس عيلة `shot()`، وبيتصلحوا بنفس
/// المساعد. مكتوبين هنا بالاسم عشان الدين يفضل معدود ومش يختفي.
const Set<String> _knownDebt = <String>{
  'test/nav_bar_shots_test.dart',
  'test/review_shots_test.dart',
  'test/surface_audit_390_more_test.dart',
  'test/surface_audit_390_test.dart',
  'test/theme_shots_test.dart',
};

void main() {
  test('مفيش مسار مطلق خاص بجهاز في lib/ أو test/', () {
    final violations = <String>[];
    final discouraged = <String>[];
    final dirs = <String>['lib', 'test'];
    if (Directory('build').existsSync()) dirs.add('build');

    for (final dir in dirs) {
      for (final entity in Directory(dir).listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        // الملف ده بيحتوي أسماء الجذور نفسها — مش مسار بيستخدمه.
        if (entity.path == 'test/no_absolute_paths_test.dart') continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          for (final root in _machineRoots) {
            if (line.contains("'$root") || line.contains('"$root')) {
              if (_knownDebt.contains(entity.path)) {
                discouraged.add('${entity.path}:${i + 1} → $root (دين)');
              } else {
                violations.add('${entity.path}:${i + 1} → $root');
              }
            }
          }
          for (final root in _discouragedRoots) {
            if (line.contains("'$root") || line.contains('"$root')) {
              discouraged.add('${entity.path}:${i + 1} → $root');
            }
          }
        }
      }
    }

    if (discouraged.isNotEmpty) {
      // ignore: avoid_print
      print('PATH-SWEEP /tmp (دين تقني، المفروض Directory.systemTemp): '
          '${discouraged.length}');
      for (final d in discouraged) {
        // ignore: avoid_print
        print('PATH-SWEEP $d');
      }
    }
    expect(violations, isEmpty,
        reason: 'مسارات مطلقة خاصة بجهاز واحد — استخدم Directory.systemTemp '
            'أو مسارًا نسبيًا داخل المشروع:\n${violations.join('\n')}');
  });
}
