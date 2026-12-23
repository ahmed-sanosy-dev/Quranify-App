import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/prayer_times.dart';

/// الوقت المعروض لازم يُقرا بالترتيب: الساعة الأول (على الشمال) وبعدها الدقايق.
///
/// الأرقام العربية-الهندية (٥ ٢ ٠) نوعها في خوارزمية الاتجاه AN، والوقت فيه
/// نقطتين (CS) بين مجموعتين — ودي حالة معروفة إنها بتقلب الترتيب في سياق
/// عربي لو النص اتعامل كوحدة واحدة. الاختبار بيقيس **موضع الحروف على الشاشة**
/// (getBoxesForSelection) مش النص المنطقي، لأن النص المنطقي سليم في الحالتين.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final loader = FontLoader('IBMPlexSansArabic');
    for (final path in <String>[
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
    ]) {
      if (!File(path).existsSync()) continue;
      loader.addFont(Future<ByteData>.value(
        ByteData.view(File(path).readAsBytesSync().buffer),
      ));
    }
    await loader.load();
  });

  /// بيرجّع (يسار أول رقم في الساعة، يسار أول رقم في الدقايق) على الشاشة.
  (double, double) _visualOrder(String label) {
    final colon = label.indexOf(':');
    expect(colon, greaterThan(0), reason: 'النص لازم يكون فيه ساعة:دقايق');
    final hourIndex = 0;
    final minuteIndex = colon + 1;
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(fontFamily: 'IBMPlexSansArabic', fontSize: 13),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    final hourBox = painter.getBoxesForSelection(
      TextSelection(baseOffset: hourIndex, extentOffset: hourIndex + 1),
    ).first;
    final minuteBox = painter.getBoxesForSelection(
      TextSelection(baseOffset: minuteIndex, extentOffset: minuteIndex + 1),
    ).first;
    painter.dispose();
    return (hourBox.left, minuteBox.left);
  }

  test('٥:٢٠ — الساعة على الشمال زي ما بيتكتب في مصر', () {
    final label = PrayerCalculator.label(DateTime(2026, 12, 15, 5, 20));
    expect(label.startsWith('٥:٢٠'), isTrue, reason: 'النص المنطقي: $label');
    final (hourLeft, minuteLeft) = _visualOrder(label);
    expect(hourLeft, lessThan(minuteLeft),
        reason: 'الساعة لازم تطلع على شمال الدقايق. النص: $label');
  });

  test('١٢:٣٦ — نفس الترتيب لما الساعة رقمين', () {
    final label = PrayerCalculator.label(DateTime(2026, 12, 15, 12, 36));
    expect(label.startsWith('١٢:٣٦'), isTrue, reason: 'النص المنطقي: $label');
    final (hourLeft, minuteLeft) = _visualOrder(label);
    expect(hourLeft, lessThan(minuteLeft),
        reason: 'الساعة لازم تطلع على شمال الدقايق. النص: $label');
  });
}
