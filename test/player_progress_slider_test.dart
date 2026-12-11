// R5 (١١ ديسمبر ٢٠٢٦): الشريط لازم يكون عقدة slider حقيقية في شجرة Flutter
// (مش بس نص) — على أندرويد TalkBack بيقرا الشجرة دي مباشرة، والـDOM على
// الويب مش الحكم.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/components/player_shapes.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/notifiers/progress_notifier.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';

import 'helpers/fake_audio_handler.dart';

class _TestPageManager extends PageManager {
  @override
  void init() {}
}

void main() {
  testWidgets('شريط التقدّم عقدة slider بقيمة وأفعال زيادة/نقصان',
      (tester) async {
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    final pageManager = _TestPageManager();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.progressNotifier.value = const ProgressBarState(
        current: Duration(seconds: 5),
        buffered: Duration(seconds: 10),
        total: Duration(seconds: 46));

    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        home: const Scaffold(body: FullCoverPlayer()),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    final node = tester.getSemantics(find.bySemanticsLabel('شريط التقدّم'));
    final data = node.getSemanticsData();
    expect(data.hasFlag(SemanticsFlag.isSlider), isTrue,
        reason: 'العقدة مش slider: $data');
    expect(data.value, isNotEmpty, reason: 'مفيش قيمة للشريط');
    expect(data.hasAction(SemanticsAction.increase), isTrue,
        reason: 'مفيش فعل زيادة');
    expect(data.hasAction(SemanticsAction.decrease), isTrue,
        reason: 'مفيش فعل نقصان');
    handle.dispose();
  });
}
