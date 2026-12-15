// ignore_for_file: deprecated_member_use
// السبحة الرقمية (FR-29): منطق العدّاد والدورات، وعرضه في الشاشة.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/tasbih_page.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tasbih_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('العدّ يصل للهدف فيغلق دورة ويبدأ من صفر', () async {
    final state = TasbihState(target: 3);
    await state.increment();
    await state.increment();
    expect(state.count, 2);
    expect(state.cycles, 0);

    await state.increment();
    expect(state.count, 3, reason: 'الرقم يثبت على الهدف حتى تُغلق الدورة');
    expect(state.cycles, 1);

    await state.increment();
    expect(state.count, 1, reason: 'اللمسة بعد الهدف تبدأ دورة جديدة من واحد');
    expect(state.cycles, 1);
  });

  test('بلا حد: العدّ لا يُغلق دورة أبدًا', () async {
    final state = TasbihState(target: 0);
    for (var i = 0; i < 150; i++) {
      await state.increment();
    }
    expect(state.count, 150);
    expect(state.cycles, 0);
    expect(state.fraction, isNull);
  });

  test('تصفير العدّاد يحفظ الدورات، وتصفير الكل يمسحها', () async {
    final state = TasbihState(target: 2);
    await state.increment();
    await state.increment();
    await state.increment();
    expect(state.cycles, 1);

    await state.reset();
    expect(state.count, 0);
    expect(state.cycles, 1);

    await state.resetAll();
    expect(state.cycles, 0);
  });

  test('تغيير الهدف يبدأ العدّ من صفر', () async {
    final state = TasbihState(target: 33);
    await state.increment();
    await state.setTarget(99);
    expect(state.count, 0);
    expect(state.target, 99);
  });

  test('الحالة ترجع بعد إعادة التشغيل', () async {
    final state = TasbihState(target: 33);
    await state.increment();
    await state.increment();

    final reloaded = TasbihState();
    await reloaded.load();
    expect(reloaded.count, 2);
    expect(reloaded.target, 33);
  });

  testWidgets('الضغط على العدّاد يزيد الرقم والتصفير يرجعه صفرًا',
      (tester) async {
    if (getIt.isRegistered<TasbihState>()) {
      await getIt.unregister<TasbihState>();
    }
    getIt.registerSingleton<TasbihState>(TasbihState(target: 33));

    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ar'), Locale('en')],
      home: const TasbihPage(),
    ));
    await tester.pump(const Duration(milliseconds: 100));

    // ١٥ ديسمبر ٢٠٢٦: العدّاد بأرقام عربية-هندية زي باقي التطبيق.
    expect(find.text('٠'), findsOneWidget);
    final counter = find.byKey(const ValueKey<String>('tasbih-ring'));
    await tester.tap(counter);
    await tester.pump();
    await tester.tap(counter);
    await tester.pump();
    await tester.tap(counter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('٣'), findsOneWidget);

    await tester.tap(find.byTooltip('تصفير'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('٠'), findsOneWidget);
  });
}
