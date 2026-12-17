// سطر «الاتصال واقف»: بيظهر لما الحالة قايمة، وبيختفي لما ترجع — وفي الأربعة
// ثيمات بألوان اللوحة وتباين كافي.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/connection_stalled_notice.dart';
import 'package:quran_fi/themes/app_themes.dart';

double _lum(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final l1 = _lum(a), l2 = _lum(b);
  final hi = math.max(l1, l2), lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  const text = 'الاتصال واقف — الصوت مش بيتقدّم.';
  const action = 'جرّب تاني';

  testWidgets('ظاهر لما الحالة قايمة، ومخفي لما لأ', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: ConnectionStalledNotice(visible: false)),
    ));
    expect(find.text(text), findsNothing);

    var retried = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ConnectionStalledNotice(visible: true, onRetry: () => retried++),
      ),
    ));
    expect(find.text(text), findsOneWidget);
    await tester.tap(find.text(action));
    expect(retried, 1, reason: 'الزرار بينادي المحاولة، مش بيوقف حاجة');
  });

  for (final spec in kTarteelThemes) {
    testWidgets('تباين السطر ≥ ٤٫٥:١ — ${spec.nameAr}', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: spec.themeData,
        home: const Scaffold(body: ConnectionStalledNotice(visible: true)),
      ));
      await tester.pumpAndSettle();
      final container = tester.widget<Container>(find.byType(Container).first);
      final bg = (container.decoration as BoxDecoration).color!;
      final t = tester
          .renderObject<RenderParagraph>(find.text(text))
          .text
          .style!
          .color!;
      final a = tester
          .renderObject<RenderParagraph>(find.text(action))
          .text
          .style!
          .color!;
      // ignore: avoid_print
      print('${spec.nameAr}: نص=${contrast(t, bg).toStringAsFixed(2)} '
          'زرار=${contrast(a, bg).toStringAsFixed(2)}');
      expect(contrast(t, bg), greaterThanOrEqualTo(4.5));
      expect(contrast(a, bg), greaterThanOrEqualTo(4.5));
    });
  }
}
