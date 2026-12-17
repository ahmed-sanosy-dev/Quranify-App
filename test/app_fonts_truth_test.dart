// ١٧ ديسمبر ٢٠٢٦ — سطر «الخطوط» في «عن التطبيق» لازم يطابق اللي في التطبيق.
//
// الاختبار ده بيفشل على النسخة القديمة: كانت القيمة نص مكتوب بالإيد
// «Cairo · Amiri · Noto Kufi» — وCairo وNoto Kufi **مش معلنين** في
// pubspec.yaml خالص، يعني التطبيق بيقول للمستخدم خطوط مش فيه.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/app_fonts.dart';

/// العيلات المعلنة تحت `fonts:` في pubspec — من الملف نفسه، مش من ذاكرة.
Set<String> declaredFamilies() {
  final List<String> lines = File('pubspec.yaml').readAsLinesSync();
  final Set<String> out = <String>{};
  int? start;
  for (int i = 0; i < lines.length; i++) {
    if (RegExp(r'^\s*fonts:\s*$').hasMatch(lines[i])) {
      start = i;
      break;
    }
  }
  if (start == null) return out;
  // عيلة الخط تحت fonts: متباعدة ٤ مسافات («    - family: X»)، وأي سطر
  // مسافته أقل معناه إننا خرجنا من القسم.
  for (int i = start + 1; i < lines.length; i++) {
    final String line = lines[i];
    if (line.trim().isEmpty) continue;
    final int indent = line.length - line.trimLeft().length;
    if (indent < 4) break;
    final RegExpMatch? m =
        RegExp(r'^\s*-\s+family:\s*(\S+)\s*$').firstMatch(line);
    if (m != null) out.add(m.group(1)!);
  }
  return out;
}

void main() {
  test('قايمة الخطوط في الكود = المعلن في pubspec', () {
    final Set<String> declared = declaredFamilies();
    expect(declared, isNotEmpty, reason: 'مقدرتش أقرا fonts: من pubspec');
    expect(
      kAppFonts.map((AppFont f) => f.family).toSet(),
      declared,
      reason: 'الكود والـpubspec اختلفوا — واحد منهم فيه عيلة مش في التاني',
    );
  });

  test('السطر اللي بيتعرض مافيهوش خط مش في التطبيق', () {
    final String label = appFontsLabel;
    // القيمة القديمة كانت بتفشل هنا بالظبط:
    for (final String ghost in <String>['Cairo', 'Noto Kufi']) {
      expect(label.contains(ghost), isFalse,
          reason: '«$ghost» مش معلن في pubspec بس بيتقال للمستخدم');
    }
    expect(label, 'IBM Plex Sans Arabic · Reem Kufi · Amiri');
  });
}
