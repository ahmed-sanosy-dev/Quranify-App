import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/surah_shapes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// أطول أسماء السور في المصحف.
const List<String> _longNames = <String>[
  'المجادلة',
  'الأنعام',
  'المطففين',
  'المزمل',
];

Widget _tileRow(String name) => Directionality(
      textDirection: TextDirection.rtl,
      child: SizedBox(
        width: 360,
        child: Row(
          children: [
            const SurahNumberBadge(number: '58', size: 38),
            const SizedBox(width: TarteelTokens.spaceMd),
            Expanded(child: SurahArabicName(text: name, size: 19)),
            const SizedBox(width: TarteelTokens.spaceXs),
            const Icon(Icons.favorite_border, size: 22),
          ],
        ),
      ),
    );

void main() {
  for (final bool dark in <bool>[false, true]) {
    final String mode = dark ? 'ليلي' : 'نهاري';
    for (final String name in _longNames) {
      testWidgets('اسم السورة «$name» لا يُقطع على عرض ٣٦٠ ($mode)',
          (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(MaterialApp(
          theme: buildTarteelTheme(
            palette: dark ? TarteelTokens.dark : TarteelTokens.light,
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
          home: Scaffold(body: Center(child: _tileRow(name))),
        ));

        // أي overflow في Flutter يُبلَّغ كخطأ في الاختبار، وهذا الفحص يوثّقه.
        expect(tester.takeException(), isNull);
        expect(find.text(name), findsOneWidget);

        final Size drawn = tester.getSize(find.text(name));
        final Size room = tester.getSize(find.byType(SurahArabicName));
        expect(drawn.width, lessThanOrEqualTo(room.width + 0.5),
            reason: 'الاسم العربي يجب أن يتقلّص داخل المساحة بدل أن يُقطع');
      });
    }
  }
}
