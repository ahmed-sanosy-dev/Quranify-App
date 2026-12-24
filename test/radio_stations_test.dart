// الإذاعات: القائمة مخزّنة مع التطبيق، وروابطها https وبتشتغل بنفس المشغّل.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:quran_fi/consts/radio_stations.dart';
import 'package:quran_fi/notifiers/play_button_notifier.dart';
import 'package:quran_fi/page_manager.dart';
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



}
