// عنصر اختيار سرعة التلاوة في الواجهة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/playback_speed_sheet.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/services/playback_speed.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget host(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<void> openSheet(
      WidgetTester tester, PlaybackSpeedSettings settings) async {
    await tester.pumpWidget(host(Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            builder: (_) => PlaybackSpeedSheet(settings: settings),
          ),
          child: const Text('افتح'),
        ),
      ),
    )));
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
  }

  testWidgets('الاختيار بيعرض السرعات الأربعة', (tester) async {
    final settings = PlaybackSpeedSettings();
    await settings.load();
    await openSheet(tester, settings);

    expect(find.text('سرعة التلاوة'), findsOneWidget);
    for (final speed in PlaybackSpeed.values) {
      expect(find.text(speed.labelAr), findsOneWidget);
    }
  });

  testWidgets('اختيار سرعة بيفعّلها ويقفل الشيت', (tester) async {
    final settings = PlaybackSpeedSettings();
    await settings.load();
    await openSheet(tester, settings);

    await tester.tap(find.text('١٫٢٥×'));
    await tester.pumpAndSettle();

    expect(settings.enabled, isTrue);
    expect(settings.appliedSpeed, 1.25);
    expect(find.text('سرعة التلاوة'), findsNothing,
        reason: 'الشيت بيقفل بعد الاختيار');
  });

  testWidgets('السرعة الحالية بتظهر مختارة', (tester) async {
    final settings = PlaybackSpeedSettings();
    await settings.load();
    await settings.choose(PlaybackSpeed.x15);
    await openSheet(tester, settings);

    final selected =
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '١٫٥×'));
    final other =
        tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '١×'));
    expect(selected.selected, isTrue);
    expect(other.selected, isFalse);
  });
}
