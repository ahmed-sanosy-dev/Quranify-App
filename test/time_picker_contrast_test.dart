// فحص بكسلي لمنتقي الوقت: خانة الساعة المحددة لازم تحتوي حبرًا غير خلفيتها.
// سبب الفحص (١٠ ديسمبر ٢٠٢٦): الخانة كانت تُرسم بلون واحد لأن onPrimary يساوي
// accent في الثيم، فالساعة المختارة لم تكن ظاهرة.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

void main() {
  testWidgets('خانة الساعة المحددة فيها أكثر من لون', (tester) async {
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

    unawaitedShow(hostContext);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final hourFinder = find.text('8');
    expect(hourFinder, findsWidgets, reason: 'الساعة الافتراضية ٨ معروضة');

    final rect = tester.getRect(hourFinder.first);
    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage());
    expect(image, isNotNull);
    final data = await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba));
    expect(data, isNotNull);

    final colors = <int>{};
    final width = image!.width;
    for (var y = rect.top.round(); y < rect.bottom.round(); y++) {
      for (var x = rect.left.round(); x < rect.right.round(); x++) {
        final offset = (y * width + x) * 4;
        if (offset + 3 >= data!.lengthInBytes) continue;
        colors.add(data.getUint32(offset));
      }
    }
    // ignore: avoid_print
    print('TIMEBOX rect=${rect.width.toStringAsFixed(0)}x'
        '${rect.height.toStringAsFixed(0)} distinctColors=${colors.length}');
    expect(colors.length, greaterThan(1),
        reason: 'خانة الساعة يجب أن تحتوي حبرًا غير لون الخلفية');
  });
}

void unawaitedShow(BuildContext context) {
  showTimePicker(
    context: context,
    initialTime: const TimeOfDay(hour: 8, minute: 0),
  );
}
