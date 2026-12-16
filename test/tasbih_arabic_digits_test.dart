// قاعدة أحمد الثابتة: كل رقم بيتعدّ يظهر عربي-هندي (٠١٢٣…).
// ١٦ ديسمبر ٢٠٢٦: اللقطة `cover-tasbih.png` كشفت تلات أماكن لاتينية على سطح
// التسبيح: «الدورات: 0» وشرائح الهدف «33» و«99» — والعدّاد نفسه كان «١٢»
// صح، يعني السطح كان مكسور في نصّه. الاختبار ده بيفشل على الكود القديم.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/tasbih_page.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tasbih_state.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<void> pumpTasbih(WidgetTester tester, TasbihState state) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (getIt.isRegistered<TasbihState>()) {
      await getIt.unregister<TasbihState>();
    }
    getIt.registerSingleton<TasbihState>(state);
    addTearDown(() {
      if (getIt.isRegistered<TasbihState>()) getIt.unregister<TasbihState>();
    });
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
          palette: TarteelTokens.dark, brightness: Brightness.dark),
      home: const TasbihPage(),
    ));
    await tester.pump();
  }

  testWidgets('مفيش رقم لاتيني على سطح التسبيح', (tester) async {
    await pumpTasbih(tester, TasbihState()..count = 12);

    final latin = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .whereType<String>()
        .where((s) => RegExp(r'[0-9]').hasMatch(s))
        .toList();
    expect(latin, isEmpty, reason: 'نصوص بأرقام لاتينية: $latin');
  });

  testWidgets('سطر الدورات بيعدّ عربي-هندي', (tester) async {
    await pumpTasbih(tester, TasbihState()..cycles = 3);
    // نص متوقع بالحرف، مش استدعاء دالة الواجهة — عشان الاختبار يشتغل على
    // الكود القديم كمان ويفشل عليه، بدل ما يقع عند التحميل.
    expect(find.text('الدورات: ٣'), findsOneWidget);
  });

  testWidgets('شرائح الهدف ٣٣ و٩٩ عربي-هندي، و«بلا حد» بكلمتين',
      (tester) async {
    await pumpTasbih(tester, TasbihState());
    expect(find.text('٣٣'), findsOneWidget);
    expect(find.text('٩٩'), findsOneWidget);
    expect(find.text('بلا حد'), findsOneWidget);
  });
}
