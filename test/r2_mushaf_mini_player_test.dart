// R2 (١٢ ديسمبر ٢٠٢٦): شاشة المصحف ما كانش فيها أي تحكم صوت — التلاوة كانت
// شغالة في الخلفية والمستخدم بيقرأ وما يقدرش يوقفها.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/modal_sheet_player.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/mushaf_page.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _T extends PageManager {
  @override
  void init() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;
  late MushafPages pages;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
    pages = await MushafPages.load(mushaf: mushaf);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerSingleton<PageManager>(_T());
  });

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

  testWidgets('مفيش تلاوة شغالة → مفيش شريط مشغّل', (tester) async {
    await tester.pumpWidget(host(const MushafPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(LittleAudioPlayer), findsNothing);
  });

  testWidgets('فيه تلاوة شغالة → شريط المشغّل ظاهر جوه المصحف', (tester) async {
    getIt<PageManager>().currentSongTitleNotifier.value = 'الفاتحة';
    await tester.pumpWidget(host(const MushafPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(LittleAudioPlayer), findsOneWidget,
        reason: 'المستخدم لازم يقدر يوقف التلاوة وهو بيقرأ');
  });

  testWidgets('القائمة بتاخد حشوة سفلية بقيمة الشريط عشان ما يتغطّاش صف',
      (tester) async {
    getIt<PageManager>().currentSongTitleNotifier.value = 'الفاتحة';
    await tester.pumpWidget(host(const MushafPage()));
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.byType(ListView).evaluate().isNotEmpty) break;
    }

    final list = tester.widget<ListView>(find.byType(ListView).first);
    final padding = list.padding as EdgeInsets;
    expect(padding.bottom, greaterThanOrEqualTo(96),
        reason: 'آخر صف كان بيتغطّى بالشريط العائم (١٧٧ بكسل على أندرويد)');
  });

  testWidgets('آخر صف في القائمة بيتحرّك فوق الشريط لما نمرّر لآخرها',
      (tester) async {
    getIt<PageManager>().currentSongTitleNotifier.value = 'الفاتحة';
    await tester.pumpWidget(host(const MushafPage()));
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.byType(ListView).evaluate().isNotEmpty) break;
    }

    await tester.drag(find.byType(ListView).first, const Offset(0, -20000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final bar = tester.getRect(find.byType(LittleAudioPlayer));
    final lastRow = tester.getRect(find.textContaining('الناس').last);
    expect(lastRow.bottom, lessThanOrEqualTo(bar.top + 1),
        reason: 'آخر صف لازم يبقى فوق الشريط العائم، مش تحته');
  });

  testWidgets('الشريط عقدتين مسمّيتين: فتح المشغّل + تشغيل/إيقاف',
      (tester) async {
    getIt<PageManager>().currentSongTitleNotifier.value = 'الفاتحة';
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(host(const MushafPage()));
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.bySemanticsLabel(RegExp('فتح المشغّل')).evaluate().isNotEmpty) {
        break;
      }
    }

    expect(find.bySemanticsLabel(RegExp('فتح المشغّل')), findsOneWidget,
        reason: 'النص عقدة مسمّاة تفتح المشغّل');
    final playPause = find.bySemanticsLabel(RegExp('^(تشغيل|إيقاف مؤقت)\$'));
    expect(playPause, findsOneWidget,
        reason: 'زر التشغيل/الإيقاف لازم يبقى عقدة منفصلة مسمّاة');
    expect(
        tester
            .getSemantics(playPause)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isTrue);

    semantics.dispose();
  });
}
