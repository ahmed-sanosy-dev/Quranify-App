// الودجت بيفتح على الآية نفسها.
//
// العيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي): الضغط على الودجت كان بيفتح التطبيق
// على شاشته الافتراضية («الختمة»)، والـintent ما كانش شايل سورة ولا آية.
//
// الاختبارات هنا بتغطي الوصلة: آية اليوم بتبعت السورة/الآية ⇒ الجسر بيقراها
// ⇒ التنقّل بيفتح صفحة المصحف على نفس الآية. رسم صفحة المصحف الكاملة مش هنا
// (تحميل المصحف كله تقيل على اختبار ويدجت).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/pages/mushaf_page.dart';
import 'package:quran_fi/services/home_widget.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

Widget host(Widget child, {GlobalKey<NavigatorState>? navigatorKey}) =>
    MaterialApp(
      navigatorKey: navigatorKey,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('الآية المستنية من الودجت بتفتح صفحة المصحف على نفس الآية',
      (tester) async {
    const channel = MethodChannel('tarteel/widget_verse');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'takePendingVerse') {
        return <String, dynamic>{'surah': 114, 'ayah': 3};
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
        host(const Scaffold(body: Text('الرئيسية')), navigatorKey: navigatorKey));
    await tester.pump();

    await openPendingWidgetVerse(
      bridge: HomeWidgetBridge(channel: channel),
      navigatorKey: navigatorKey,
    );
    // بنبني الصفحة الجديدة من غير ما نستنى تحميل المصحف كله (pumpAndSettle
    // على المصحف الكامل بتاخد دقايق).
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(navigatorKey.currentState!.canPop(), isTrue,
        reason: 'لازم يكون فيه صفحة اتدفعت');

    final page = tester.widget<MushafPage>(find.byType(MushafPage));
    expect(page.initialSurah, 114);
    expect(page.initialAyah, 3,
        reason: 'التنقّل لازم يودّي على نفس الآية اللي في الودجت');

    // بنقفل الصفحة عشان تحميل المصحف ما يفضلش شغال لباقي الاختبارات.
    navigatorKey.currentState!.pop();
    await tester.pump();
  });

  testWidgets('مفيش آية مستنية ⇒ مفيش تنقّل', (tester) async {
    const channel = MethodChannel('tarteel/widget_none');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => null);
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
        host(const Scaffold(body: Text('الرئيسية')), navigatorKey: navigatorKey));
    await tester.pump();

    await openPendingWidgetVerse(
      bridge: HomeWidgetBridge(channel: channel),
      navigatorKey: navigatorKey,
    );
    await tester.pump();

    expect(find.byType(MushafPage), findsNothing);
    expect(find.text('الرئيسية'), findsOneWidget);
  });

}
