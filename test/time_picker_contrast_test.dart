// فحص بكسلي لمنتقي الوقت.
// سبب الفحص (١٠ ديسمبر ٢٠٢٦): خانة الساعة كانت تُرسم بلون واحد بلا أرقام لأن
// onPrimary يساوي accent في الثيم. وبعد إصلاح الأرقام ظهرت الخانتان بنفس
// الخلفية، فلم يكن شيء يدل على الخانة الشغالة.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

class _BoxSample {
  _BoxSample(this.rect, this.dominant, this.colors);

  final Rect rect;
  final int dominant;
  final Set<int> colors;

  String get hex => '#${(dominant & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
}

void main() {
  testWidgets('الخانة النشطة تختلف خلفيتها عن الخاملة وفيها حبر ظاهر',
      (tester) async {
    final boundaryKey = GlobalKey();
    late BuildContext hostContext;

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MaterialApp(
          theme: buildTarteelTheme(
            palette: TarteelTokens.dark,
            brightness: Brightness.dark,
          ),
          home: Builder(
            builder: (context) {
              hostContext = context;
              return const Scaffold(body: SizedBox.expand());
            },
          ),
        ),
      ),
    );

    showPicker(hostContext);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final hourFinder = find.text('8');
    final minuteFinder = find.text('00');
    expect(hourFinder, findsWidgets, reason: 'الساعة الافتراضية ٨ معروضة');
    expect(minuteFinder, findsWidgets, reason: 'الدقائق ٠٠ معروضة');

    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage());
    expect(image, isNotNull);
    final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba));
    expect(data, isNotNull);

    _BoxSample sample(Finder finder) {
      final glyph = tester.getRect(finder.first);
      // الخلفية تُقاس من الحلقة حول النص داخل الخانة، والحبر من مستطيل النص.
      final box = glyph.inflate(22);
      final counts = <int, int>{};
      final width = image!.width;
      for (var y = box.top.round(); y < box.bottom.round(); y++) {
        for (var x = box.left.round(); x < box.right.round(); x++) {
          if (glyph.inflate(1).contains(Offset(x.toDouble(), y.toDouble()))) {
            continue;
          }
          final offset = (y * width + x) * 4;
          if (offset + 3 >= data!.lengthInBytes) continue;
          final pixel = (data.getUint32(offset) >> 8) & 0xFFFFFF;
          counts[pixel] = (counts[pixel] ?? 0) + 1;
        }
      }
      final ink = <int>{};
      for (var y = glyph.top.round(); y < glyph.bottom.round(); y++) {
        for (var x = glyph.left.round(); x < glyph.right.round(); x++) {
          final offset = (y * width + x) * 4;
          if (offset + 3 >= data!.lengthInBytes) continue;
          ink.add((data.getUint32(offset) >> 8) & 0xFFFFFF);
        }
      }
      var dominant = 0;
      var best = -1;
      counts.forEach((color, count) {
        if (count > best) {
          best = count;
          dominant = color;
        }
      });
      return _BoxSample(glyph, dominant, ink);
    }

    final hour = sample(hourFinder);
    final minute = sample(minuteFinder);

    // ignore: avoid_print
    print('PICKER hourBg=${hour.hex} minuteBg=${minute.hex} '
        'hourInkColors=${hour.colors.length} minuteInkColors=${minute.colors.length} '
        'hourRect=${hour.rect.width.toStringAsFixed(0)}x'
        '${hour.rect.height.toStringAsFixed(0)}');

    expect(hour.colors.length, greaterThan(1),
        reason: 'خانة الساعة يجب أن تحتوي حبرًا غير لون الخلفية');
    expect(minute.colors.length, greaterThan(1),
        reason: 'خانة الدقائق يجب أن تحتوي حبرًا غير لون الخلفية');
    expect(hour.dominant, isNot(minute.dominant),
        reason: 'الخانة النشطة يجب أن تختلف خلفيتها عن الخانة الخاملة');
  });
}

void showPicker(BuildContext context) {
  showTimePicker(
    context: context,
    initialTime: const TimeOfDay(hour: 8, minute: 0),
  );
}
