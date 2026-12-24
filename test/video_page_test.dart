// شاشة التلاوة المرئية: وقف الصوت قبل الفيديو، وحالة الفشل المقروءة، وإيقاف
// الفيديو لما التطبيق يروح للخلفية.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/video_lectures.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/tilawa_video_page.dart';
import 'package:quran_fi/pages/videos_page.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'helpers/fake_audio_handler.dart';

class FakeVideoPlatform extends VideoPlayerPlatform {
  final List<String> calls = <String>[];
  bool failCreate = false;

  @override
  Future<void> init() async {
    calls.add('init');
  }

  @override
  Future<int?> create(DataSource dataSource) async {
    calls.add('create');
    if (failCreate) throw PlatformException(code: 'VideoError');
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int textureId) {
    if (failCreate) {
      return Stream<VideoEvent>.error(
          PlatformException(code: 'VideoError', message: 'boom'));
    }
    return Stream<VideoEvent>.fromIterable(<VideoEvent>[
      VideoEvent(
        eventType: VideoEventType.initialized,
        duration: const Duration(minutes: 5),
        size: const Size(1280, 720),
      ),
    ]);
  }

  @override
  Future<void> dispose(int textureId) async {
    calls.add('dispose');
  }

  @override
  Future<void> setLooping(int textureId, bool looping) async {}

  @override
  Future<void> play(int textureId) async {
    calls.add('play');
  }

  @override
  Future<void> pause(int textureId) async {
    calls.add('pause');
  }

  @override
  Future<void> setVolume(int textureId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int textureId, double speed) async {}

  @override
  Future<void> seekTo(int textureId, Duration position) async {}

  @override
  Future<Duration> getPosition(int textureId) async => Duration.zero;

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Widget buildView(int textureId) =>
      const SizedBox.expand(key: ValueKey<String>('fake-video-surface'));
}

const TilawaVideo sample =
    TilawaVideo(1, 'الفاتحة', 'https://example.invalid/001.mp4', 39);

Widget host(Widget child) => MaterialApp(
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

void main() {
  late FakeVideoPlatform platform;
  late FakeAudioHandler handler;
  late PageManager pageManager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    platform = FakeVideoPlatform();
    VideoPlayerPlatform.instance = platform;
    handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    pageManager = PageManager();
    getIt.registerSingleton<PageManager>(pageManager);
  });

  testWidgets('فتح فيديو بيوقف التلاوة الصوتية الأول (مفيش صوتين مع بعض)',
      (tester) async {
    await tester.pumpWidget(host(const TilawaVideoPage(video: sample)));
    await tester.pumpAndSettle();

    expect(handler.commands, contains('pause'));
  });

  testWidgets('بعد التحميل بيظهر المشغّل وشريط التقدّم', (tester) async {
    await tester.pumpWidget(host(const TilawaVideoPage(video: sample)));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey<String>('fake-video-surface')),
        findsOneWidget);
    expect(find.byType(VideoProgressIndicator), findsOneWidget);
    expect(platform.calls, contains('play'));
  });

  testWidgets('الفيديو بيقف لما التطبيق يروح للخلفية', (tester) async {
    await tester.pumpWidget(host(const TilawaVideoPage(video: sample)));
    await tester.pumpAndSettle();
    platform.calls.clear();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();

    expect(platform.calls, contains('pause'),
        reason: 'من غير كده الصوت بيكمل من غير أي وسيلة إيقاف');
  });

  testWidgets('فشل التحميل: نص أبيض مقروء + زر «جرّب تاني»', (tester) async {
    platform.failCreate = true;
    await tester.pumpWidget(host(const TilawaVideoPage(video: sample)));
    // مؤشّر التحميل بيلف، فبنقدّم الزمن يدويًا بدل pumpAndSettle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final message = find.textContaining('مش قادر يشغّل التلاوة');
    expect(message, findsOneWidget);
    final text = tester.widget<Text>(message);
    expect(text.style?.color, Colors.white,
        reason: 'كان بلون surface الغامق على خلفية سوداء = غير مقروء');
    expect(find.text('جرّب تاني'), findsOneWidget);
  });

  testWidgets('زر «جرّب تاني» بيعيد المحاولة فعلاً', (tester) async {
    platform.failCreate = true;
    await tester.pumpWidget(host(const TilawaVideoPage(video: sample)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    platform.failCreate = false;
    platform.calls.clear();
    await tester.tap(find.text('جرّب تاني'));
    await tester.pumpAndSettle();

    expect(platform.calls, contains('create'));
    expect(find.byKey(const ValueKey<String>('fake-video-surface')),
        findsOneWidget);
    expect(find.textContaining('مش قادر يشغّل التلاوة'), findsNothing);
  });
}
