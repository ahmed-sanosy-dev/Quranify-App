import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/components/player_shapes.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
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
  // R5 (١١ ديسمبر ٢٠٢٦): المشغّل كان بيظهر في شجرة السيمانتكس كعقدة واحدة
  // مدمجة في «غلاف كامل» و«بسيط مفتوح» — قارئ الشاشة مش قادر يوصل لأزرار
  // التشغيل. الاختبار ده بيثبت إن كل شكل فيه أزرار بعقدها وتسمياتها.
  testWidgets('كل شكل من أشكال المشغّل فيه أزرار تحكم بتسميات', (tester) async {
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _TestPageManager());

    for (final shape in ['fullCover', 'minimal', 'floating']) {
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
          home: Scaffold(
            body: shape == 'fullCover'
                ? const FullCoverPlayer()
                : shape == 'minimal'
                    ? const MinimalPlayer()
                    : const FloatingCardPlayer(),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      final nodes = <String>[];
      final unnamedButtons = <String>[];
      void walk(SemanticsNode n) {
        if (n.label.isNotEmpty) nodes.add('${n.rect.size.width.round()}x${n.rect.size.height.round()} ${n.label}');
        final data = n.getSemanticsData();
        if (n.label.isEmpty &&
            (data.hasFlag(SemanticsFlag.isButton) ||
                data.hasAction(SemanticsAction.tap))) {
          unnamedButtons.add(
              '${n.rect.size.width.round()}x${n.rect.size.height.round()}');
        }
        n.visitChildren((c) {
          walk(c);
          return true;
        });
      }

      walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);

      expect(unnamedButtons, isEmpty,
          reason: '$shape: أزرار بدون تسمية: $unnamedButtons');
      expect(nodes.length, greaterThanOrEqualTo(8),
          reason: '$shape: عقد قليلة جدًا (مدمجة): $nodes');
      // R5: ممنوع عقدتين على نفس الشريط (عربي + «Progress bar» إنجليزي).
      final bars = nodes.where((n) => n.contains('شريط التقدّم')).toList();
      expect(bars.length, 1, reason: '$shape: عقد شريط مكرّرة: $bars');
      expect(nodes.any((n) => n.toLowerCase().contains('progress bar')), isFalse,
          reason: '$shape: لسه فيه «Progress bar» إنجليزي: $nodes');
      for (final expected in [
        'تشغيل',
        'السورة التالية',
        'السورة السابقة',
        'إضافة إلى المفضلة'
      ]) {
        expect(nodes.any((n) => n.contains(expected)), isTrue,
            reason: '$shape: مفيش عقدة «$expected» — $nodes');
      }
      handle.dispose();
    }
  });
}
