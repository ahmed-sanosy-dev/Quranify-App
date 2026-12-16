// قاعدة «مفيش عربي تحت ١١px» — حارس على **كل الكود**، مش على الشاشات المولّدة.
//
// `min_text_size_test` بيرندر ١٠ أسطح وبيمسح اللي بيترسم. ده بيسيب ملفات مش
// بتترسم في الأسطح دي (بطاقات، حوارات، شرائط). الحارس ده بيمشي على `lib/`
// كلها ويفشل لو لقى `fontSize:` برقم أقل من ١١ من غير تعليق استثناء صريح.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// الحد الأدنى لنص عربي.
const double minArabicSize = 11;

/// علامة الاستثناء: الحالة لازم تكون **رقم** مش نص، ومكتوب سببها في نفس المكان.
const String exemptionMarker = 'numeral-exempt';

void main() {
  test('مفيش fontSize تحت ١١ في lib/ من غير استثناء مكتوب', () {
    final offenders = <String>[];
    final sizePattern = RegExp(r'fontSize:\s*([0-9]+(?:\.[0-9]+)?)');
    final constPattern = RegExp(r'=\s*([0-9]+(?:\.[0-9]+)?)\s*;');

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final match = sizePattern.firstMatch(line);
        if (match != null) {
          final size = double.parse(match.group(1)!);
          if (size >= minArabicSize) continue;
          // الاستثناء لازم يكون في نفس السطر أو السطرين اللي قبله.
          final context = <String>[
            line,
            if (i > 0) lines[i - 1],
            if (i > 1) lines[i - 2],
          ].join(' ');
          if (context.contains(exemptionMarker)) continue;
          offenders.add('${entity.path}:${i + 1} — fontSize: $size');
          continue;
        }
        // أسماء زي `digitSize = 8;`
        final c = constPattern.firstMatch(line);
        if (c == null) continue;
        final name = line.trimLeft();
        if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*\s*=').hasMatch(name)) continue;
        if (!RegExp(r'Size|size|Font|font').hasMatch(name)) continue;
        final size = double.parse(c.group(1)!);
        if (size >= minArabicSize) continue;
        final context = <String>[
          line,
          if (i > 0) lines[i - 1],
          if (i > 1) lines[i - 2],
        ].join(' ');
        if (context.contains(exemptionMarker)) continue;
        offenders.add('${entity.path}:${i + 1} — $name');
      }
    }

    expect(offenders, isEmpty,
        reason:
            'نص/مقاس تحت ١١px من غير استثناء مكتوب:\n${offenders.join('\n')}');
  });
}
