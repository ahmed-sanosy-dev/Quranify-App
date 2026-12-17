import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/surah_page.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

void main() {
  testWidgets('probe2', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    final pm = PageManager();
    getIt.registerSingleton<PageManager>(pm);
    pm.init();
    pm.currentSurahArabicTitleNotifier.value = 'النساء';
    handler.queue.add(const <MediaItem>[
      MediaItem(id: '004', title: 'النساء', duration: Duration(minutes: 12))
    ]);
    handler.mediaItem.add(const MediaItem(
        id: '004', title: 'النساء', duration: Duration(minutes: 12)));
    handler.playbackState.add(PlaybackState(
      playing: false,
      processingState: AudioProcessingState.ready,
      updatePosition: Duration.zero,
      updateTime: DateTime(2026, 12, 17, 12),
      speed: 1.0,
    ));
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: ViewShapeProvider(),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
            palette: TarteelTokens.dark, brightness: Brightness.dark),
        home: const SurahPage(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    for (final e in tester.widgetList(find.byType(Text))) {
      final t = e as Text;
      final d = t.data ?? '';
      if (d.contains('٠') || d.contains(':')) {
        final r = tester.getRect(find.byWidget(t));
        // ignore: avoid_print
        print('TT "$d" w=${r.width} h=${r.height}');
      }
    }
  });
}
