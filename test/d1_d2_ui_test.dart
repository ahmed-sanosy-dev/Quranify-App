// D1/D2 على مستوى الشاشة (١١ ديسمبر ٢٠٢٦): الرقم اللي المستخدم بيشوفه على
// شريط التقدّم لازم يكون المدة الحقيقية من durationStream، مش المدة القديمة
// المخزّنة في mediaItem. أرقام القبول: السديس الفاتحة ٠:٣٥ (مش ٠:٤٦)،
// والبقرة ٢:٠١:٠٤، وبعد السحب لازم يفضل في مدة وفي موضع على الشريط.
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

  /// عنصر شايل مدة قديمة (٤٦ ثانية) زي اللي كان بيوصل من التشغيل السابق.
  MediaItem staleItem(String id, String title) => MediaItem(
        id: id,
        title: title,
        duration: const Duration(seconds: 46),
        extras: {'arabicTitle': title, 'url': 'https://x/$id.mp3'},
      );

  Future<void> pumpProgress(WidgetTester tester) async {
    await tester.pumpWidget(host(const PlayerProgress()));
    await tester.pump();
  }

  // الشريط بيرسم نص الوقت بـTextPainter (مش Text widgets)، فالمقروء من
  // الشجرة هو القيم اللي الشريط بيرسمها فعلًا.
  Duration barTotal(WidgetTester tester) =>
      tester.widget<ProgressBar>(find.byType(ProgressBar)).total;

  Duration barCurrent(WidgetTester tester) =>
      tester.widget<ProgressBar>(find.byType(ProgressBar)).progress;

  testWidgets('D1: السديس الفاتحة بيقرأ ٠:٣٥ مش ٠:٤٦', (tester) async {
    await pumpProgress(tester);
    handler.mediaItem.add(staleItem('001', 'الفاتحة'));
    handler.announceDuration(const Duration(milliseconds: 34930));
    await tester.pump();
    await tester.pump();

    expect(barTotal(tester), const Duration(milliseconds: 34930),
        reason: 'المدة اللي الشريط بيرسمها لازم تكون ٠:٣٥ من durationStream');
    expect(barTotal(tester), isNot(const Duration(seconds: 46)),
        reason: 'مدة mediaItem القديمة ما توصلش للشريط');
  });

  testWidgets('D1: البقرة بتقرأ ٢:٠١:٠٤', (tester) async {
    await pumpProgress(tester);
    handler.mediaItem.add(staleItem('002', 'البقرة'));
    handler.announceDuration(const Duration(hours: 2, minutes: 1, seconds: 4));
    await tester.pump();
    await tester.pump();

    expect(barTotal(tester), const Duration(hours: 2, minutes: 1, seconds: 4));
    expect(barTotal(tester), isNot(const Duration(seconds: 46)));
  });

  testWidgets('D2: بعد سحب الشريط فيه مدة وفيه موضع', (tester) async {
    await pumpProgress(tester);
    handler.mediaItem.add(staleItem('001', 'الفاتحة'));
    handler.announceDuration(const Duration(milliseconds: 34930));
    await tester.pump();
    await tester.pump();

    final bar = tester.getRect(find.byType(ProgressBar));
    // سحب لحوالي ٦٠٪ من عرض الشريط.
    await tester.tapAt(Offset(bar.left + bar.width * 0.6, bar.center.dy));
    await tester.pump();
    await tester.pump();

    // المدة لسه على الشريط، والموضع بقى رقم مش صفر.
    expect(barTotal(tester), const Duration(milliseconds: 34930),
        reason: 'الشريط لازم يفضل عارف المدة بعد السحب');
    expect(barCurrent(tester), greaterThan(Duration.zero),
        reason: 'بعد السحب لازم يفضل فيه موضع، مش ٠:٠٠');
    expect(barCurrent(tester), lessThanOrEqualTo(const Duration(milliseconds: 34930)));
    // والسحب اتحوّل لطلب عند المشغّل جوّه المدة الحقيقية.
    expect(handler.seeks, isNotEmpty);
    expect(handler.seeks.last.inSeconds, lessThanOrEqualTo(35));
    expect(handler.seeks.last.inSeconds, greaterThan(0));
  });
}
