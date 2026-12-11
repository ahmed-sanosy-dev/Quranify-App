// الإذاعات: القائمة مخزّنة مع التطبيق، وروابطها https وبتشتغل بنفس المشغّل.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/radio_stations.dart';
import 'package:quran_fi/pages/radio_page.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

void main() {
  test('١٧٧ إذاعة بمعرّفات فريدة وأسماء وروابط سليمة', () {
    expect(radioStations.length, 177);
    expect(radioStations.map((s) => s.id).toSet().length, radioStations.length);
    for (final station in radioStations) {
      expect(station.name.trim(), isNotEmpty);
      expect(station.url, startsWith('https://'));
      expect(station.url, isNot(contains(' ')));
    }
  });

  testWidgets('الصفحة بتعرض الإذاعات وبتفلتر بالاسم', (tester) async {
    await tester.pumpWidget(host(const RadioPage(stations: <RadioStation>[
      RadioStation(1, 'إبراهيم الأخضر', 'https://backup.qurango.net/radio/a'),
      RadioStation(2, 'أحمد العجمي', 'https://backup.qurango.net/radio/b'),
    ])));
    await tester.pumpAndSettle();

    expect(find.text('إبراهيم الأخضر'), findsOneWidget);
    expect(find.text('أحمد العجمي'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'العجمي');
    await tester.pumpAndSettle();
    expect(find.text('أحمد العجمي'), findsOneWidget);
    expect(find.text('إبراهيم الأخضر'), findsNothing);

    await tester.enterText(find.byType(TextField), 'مفيش');
    await tester.pumpAndSettle();
    expect(find.text('مفيش إذاعة بالاسم ده'), findsOneWidget);
  });
}
