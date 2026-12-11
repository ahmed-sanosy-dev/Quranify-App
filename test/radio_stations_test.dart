// الإذاعات: القائمة مخزّنة مع التطبيق، وروابطها https وبتشتغل بنفس المشغّل.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:quran_fi/consts/radio_stations.dart';
import 'package:quran_fi/notifiers/play_button_notifier.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/radio_page.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

void main() {
  late FakeAudioHandler handler;
  late PageManager pageManager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = FakeAudioHandler();
    if (GetIt.I.isRegistered<AudioHandler>()) {
      GetIt.I.unregister<AudioHandler>();
    }
    GetIt.I.registerSingleton<AudioHandler>(handler);
    if (GetIt.I.isRegistered<PageManager>()) {
      GetIt.I.unregister<PageManager>();
    }
    pageManager = PageManager();
    GetIt.I.registerSingleton<PageManager>(pageManager);
  });

  tearDown(() {
    if (GetIt.I.isRegistered<PageManager>()) GetIt.I.unregister<PageManager>();
    if (GetIt.I.isRegistered<AudioHandler>()) GetIt.I.unregister<AudioHandler>();
  });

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

  // عيب: ٣ إذاعات بنفس الاسم (محمود خليل الحصري). المطابقة بالاسم كانت
  // بتعرض الإذاعة الغلط في شريط «شغّال الآن»، فبقت بالمعرّف.
  testWidgets('شريط التشغيل بيعرف الإذاعة بمعرّفها مش باسمها', (tester) async {
    const stations = <RadioStation>[
      RadioStation(74, 'محمود خليل الحصري', 'https://example.invalid/a'),
      RadioStation(75, 'محمود خليل الحصري', 'https://example.invalid/b'),
    ];
    await tester.pumpWidget(host(const RadioPage(stations: stations)));
    await tester.pumpAndSettle();
    expect(find.textContaining('شغّال الآن'), findsNothing);

    pageManager.currentMediaIdNotifier.value = 'radio:75';
    pageManager.playButtonNotifier.value = ButtonState.playing;
    await tester.pumpAndSettle();

    expect(find.text('شغّال الآن: محمود خليل الحصري'), findsOneWidget);

    // إذاعة مش موجودة في القائمة: مفيش شريط.
    pageManager.currentMediaIdNotifier.value = 'radio:999';
    await tester.pumpAndSettle();
    expect(find.textContaining('شغّال الآن'), findsNothing);
  });

  testWidgets('الشريط بيقول «متوقف» لما البثّ يكون واقف', (tester) async {
    const stations = <RadioStation>[
      RadioStation(63, 'ماهر المعيقلي', 'https://example.invalid/c'),
    ];
    await tester.pumpWidget(host(const RadioPage(stations: stations)));
    pageManager.currentMediaIdNotifier.value = 'radio:63';
    pageManager.playButtonNotifier.value = ButtonState.paused;
    await tester.pumpAndSettle();

    expect(find.text('متوقف: ماهر المعيقلي'), findsOneWidget);
    expect(find.textContaining('شغّال الآن'), findsNothing);
  });
}
