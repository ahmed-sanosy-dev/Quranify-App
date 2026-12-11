// R5-١ وR5-٢ (١١ ديسمبر ٢٠٢٦): لسه فيه لاتيني في مكانين.
//   R5-١: تسمية قارئ الشاشة لبطاقة السورة كانت «الفاتحة Al-Fatihah» بينما
//         النص الظاهر «١ · الفاتحة».
//   R5-٢: بطاقة «آخر ما شغّلت» في الرئيسية كانت بتعرض «الفاتحة / Al-Fatihah»
//         فوق بعض، عكس باقي البطاقات.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/view_shapes.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/components/surah_shapes.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

import 'helpers/fake_audio_handler.dart';

class _TestPageManager extends PageManager {
  @override
  void init() {}
}

void main() {
  final fatiha = Surah(
      id: 1,
      title: 'Al-Fatihah',
      arabicTitle: 'الفاتحة',
      revelationPlace: 'makkah',
      versesCount: 7);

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

  testWidgets('تسمية بطاقة السورة عربية زي النص الظاهر', (tester) async {
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _TestPageManager());

    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(CustomScrollView(
      slivers: [
        SurahShapesSliver(
          shape: SurahListShape.grid,
          surahs: [fatiha],
          onTap: (_) {},
          onLongPress: (_) {},
        ),
      ],
    )));
    await tester.pump();

    final labels = <String>[];
    void walk(SemanticsNode node) {
      if (node.label.isNotEmpty) labels.add(node.label);
      node.visitChildren((child) {
        walk(child);
        return true;
      });
    }

    walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);

    // التسمية هي النص الظاهر نفسه: رقم + اسم + سطر المعلومات، عربي بالكامل.
    expect(labels.any((label) => label.contains('الفاتحة')), isTrue,
        reason: 'التسميات: $labels');
    expect(labels.any((label) => label.contains('مكية')), isTrue,
        reason: 'تسمية الكارت لازم تقول نفس اللي بيترسم: $labels');
    expect(labels.any((label) => label.toLowerCase().contains('fatihah')),
        isFalse,
        reason: 'لسه فيه لاتيني في التسمية: $labels');
    handle.dispose();
  });
}
