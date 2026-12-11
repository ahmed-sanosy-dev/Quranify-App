// D1/D2 بعد إعادة قياس R6 على fc05271 (١١ ديسمبر ٢٠٢٦).
//
// القاعدة القديمة «المدة من durationStream وحده» كانت انحدار: على الويب
// المشغّل ما بيعلنش المدة، فالشريط بقى ٠:٠٠/٠:٠٠ والصوت شغال. القاعدة
// الجديدة مصدرين بحارس هوية:
//   • durationStream لما يعلن مدة للمقطع الحالي (المرجع، وبيتحفظ).
//   • MediaItem.duration لو المشغّل ما أكدش المقطع ده قبل كده.
//   • المقطع اللي ليه مدة مؤكدة ما بيتأثرش بقيمة جديدة شايلها عنصر جديد.
//   • مفيش مدة معروفة → «—» مش ٠:٠٠ كذّاب.
import 'package:audio_service/audio_service.dart';
import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:quran_fi/components/player_shapes.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

void main() {
  late FakeAudioHandler handler;
  late PageManager pageManager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (GetIt.instance.isRegistered<PageManager>()) {
      GetIt.instance.unregister<PageManager>();
    }
    if (GetIt.instance.isRegistered<AudioHandler>()) {
      GetIt.instance.unregister<AudioHandler>();
    }
    handler = FakeAudioHandler();
    GetIt.instance.registerSingleton<AudioHandler>(handler);
    GetIt.instance.registerLazySingleton<PageManager>(() => PageManager());
    pageManager = GetIt.instance<PageManager>();
    pageManager.init();
  });

  Widget host(Widget child) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: Scaffold(body: child),
      );

  MediaItem item(String id, String title, {Duration? duration}) => MediaItem(
        id: id,
        title: title,
        duration: duration,
        extras: {'arabicTitle': title, 'url': 'https://x/$id.mp3'},
      );

  Duration barTotal(WidgetTester tester) =>
      tester.widget<ProgressBar>(find.byType(ProgressBar)).total;

  Duration barCurrent(WidgetTester tester) =>
      tester.widget<ProgressBar>(find.byType(ProgressBar)).progress;

  Future<void> pumpProgress(WidgetTester tester) async {
    await tester.pumpWidget(host(const PlayerProgress()));
    await tester.pump();
  }

  testWidgets('المشغّل بيعلن المدة: الشريط بياخدها منه', (tester) async {
    await pumpProgress(tester);
    handler.mediaItem.add(item('sudais-001', 'الفاتحة',
        duration: const Duration(seconds: 46)));
    handler.announceDuration(const Duration(milliseconds: 34926));
    await tester.pump();
    await tester.pump();

    expect(barTotal(tester), const Duration(milliseconds: 34926),
        reason: 'مدة المشغّل هي المرجع');
  });

  testWidgets('الويب: مفيش durationStream — مدة العنصر بتتقبل',
      (tester) async {
    await pumpProgress(tester);
    handler.mediaItem.add(item('afasy-002', 'البقرة',
        duration: const Duration(seconds: 7264)));
    await tester.pump();
    await tester.pump();

    expect(barTotal(tester), const Duration(seconds: 7264),
        reason: 'من غير المشغّل، مدة المقطع نفسه هي المعلومة الوحيدة');
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('عنصر جديد شايل مدة مقطع قديم ما بيغلبش المدة المؤكدة',
      (tester) async {
    await pumpProgress(tester);
    // السديس الفاتحة: المشغّل أكد ٣٤٫٩٣ ثانية.
    handler.mediaItem.add(item('sudais-001', 'الفاتحة'));
    handler.announceDuration(const Duration(milliseconds: 34926));
    await tester.pump();
    await tester.pump();
    expect(barTotal(tester), const Duration(milliseconds: 34926));

    // عنصر جديد لنفس السورة شايل مدة ٠:٤٦ القديمة.
    handler.mediaItem.add(item('sudais-001', 'الفاتحة',
        duration: const Duration(seconds: 46)));
    await tester.pump();
    await tester.pump();

    expect(barTotal(tester), const Duration(milliseconds: 34926),
        reason: 'المدة المؤكدة من المشغّل ما تتغلبش بقيمة قديمة');
  });

  testWidgets('مفيش مدة معروفة: شرطة بدل ٠:٠٠', (tester) async {
    await pumpProgress(tester);
    handler.mediaItem.add(item('sudais-001', 'الفاتحة'));
    handler.playbackState.add(PlaybackState(
      playing: true,
      processingState: AudioProcessingState.ready,
      updatePosition: const Duration(seconds: 12),
      updateTime: DateTime.now(),
      speed: 1.0,
    ));
    await tester.pump();
    await tester.pump();

    expect(find.text('—'), findsOneWidget,
        reason: 'مدة مجهولة تتكتب شرطة، مش ٠:٠٠ كذّاب');
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.byType(ProgressBar), findsNothing);
    // والموضع المعروف لسه معروض.
    expect(find.text(PlayerProgress.clockLabel(
            pageManager.progressNotifier.value.current)),
        findsOneWidget);
  });

  testWidgets('بعد سحب الشريط فيه مدة وفيه موضع', (tester) async {
    await pumpProgress(tester);
    handler.mediaItem.add(item('afasy-001', 'الفاتحة',
        duration: const Duration(seconds: 46)));
    await tester.pump();
    await tester.pump();

    final bar = tester.getRect(find.byType(ProgressBar));
    await tester.tapAt(Offset(bar.left + bar.width * 0.6, bar.center.dy));
    await tester.pump();
    await tester.pump();

    expect(barTotal(tester), const Duration(seconds: 46),
        reason: 'الشريط لازم يفضل عارف المدة بعد السحب');
    expect(barCurrent(tester), greaterThan(Duration.zero),
        reason: 'بعد السحب لازم يفضل فيه موضع');
    expect(handler.seeks, isNotEmpty);
    expect(handler.seeks.last.inSeconds, lessThanOrEqualTo(46));
    expect(handler.seeks.last.inSeconds, greaterThan(0));
  });

  testWidgets('تغيير المقطع: الشريط بيصفّر ثم ياخد مدة المقطع الجديد',
      (tester) async {
    await pumpProgress(tester);
    handler.mediaItem.add(item('afasy-002', 'البقرة',
        duration: const Duration(seconds: 7264)));
    await tester.pump();
    await tester.pump();
    expect(barTotal(tester), const Duration(seconds: 7264));

    handler.mediaItem.add(item('sudais-001', 'الفاتحة',
        duration: const Duration(milliseconds: 34926)));
    await tester.pump();
    await tester.pump();
    expect(barTotal(tester), const Duration(milliseconds: 34926),
        reason: 'مدة المقطع الجديد مش القديم');
  });
}
