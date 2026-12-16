// ignore_for_file: deprecated_member_use
// شاشة التنزيل (FR-25) والتنزيلات المتقدمة (FR-33): الحالات المعروضة
// والأزرار التي تستدعي مدير التنزيل.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/downloads_page.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SilentSource implements DownloadSource {
  @override
  Stream<DownloadProgress> start({
    required int surahId,
    required int reciterId,
  }) =>
      const Stream<DownloadProgress>.empty();

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {}
}

Future<void> pumpPage(WidgetTester tester, DownloadManager manager) async {
  if (getIt.isRegistered<DownloadManager>()) {
    await getIt.unregister<DownloadManager>();
  }
  getIt.registerSingleton<DownloadManager>(manager);
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('ar'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ar'), Locale('en')],
      home: const DownloadsPage(),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('قائمة فاضية: رسالة واضحة وملاحظة أندرويد على منصة أخرى',
      (tester) async {
    final manager = DownloadManager(
      source: _SilentSource(),
      isSupported: false,
    );
    addTearDown(manager.dispose);
    await pumpPage(tester, manager);

    expect(find.text('لا تنزيلات بعد'), findsOneWidget);
    expect(
      find.textContaining('أندرويد فقط'),
      findsOneWidget,
      reason: 'الشاشة تقول إن التنزيل أندرويد فقط على المنصات الأخرى',
    );
    expect(find.text('حذف كل التنزيلات'), findsNothing);
  });

  testWidgets('كل حالة لها تسمية عربية وزوجها من الأزرار', (tester) async {
    final manager = DownloadManager(
      source: _SilentSource(),
      isSupported: false,
    );
    addTearDown(manager.dispose);
    await pumpPage(tester, manager);
    manager.seedDemoTasksForTest();
    await tester.pump();

    // النص اتغيّر في l10n إلى صيغة «سور في القائمة» (جمع عربي صحيح) بعد ما
    // اتكتب الاختبار؛ التوقّع هنا بقى مطابق للنص الحالي. الكلمة نفسها قرار
    // منتج مش إصلاح.
    // ١٦ ديسمبر ٢٠٢٦: كان الاختبار ده بيثبّت العيب نفسه — «5» لاتينية.
    // الرقم بقى بيوصل منسّق من l10n.digits، فالمتوقع «٥».
    expect(find.text('٥ سور في القائمة'), findsOneWidget);
    expect(find.text('جارٍ التنزيل'), findsOneWidget);
    expect(find.text('تم التنزيل'), findsOneWidget);
    expect(find.text('موقوف'), findsOneWidget);
    expect(find.text('في الانتظار'), findsOneWidget);

    // إيقاف للمهمة الجارية، استئناف للموقوفة، وإلغاء لكل مهمة معروضة.
    expect(find.byTooltip('إيقاف مؤقت'), findsOneWidget);
    expect(find.byTooltip('استئناف'), findsOneWidget);
    expect(find.byTooltip('إلغاء التنزيل'), findsAtLeastNWidgets(3));

    // المهمة الفاشلة أسفل القائمة: ننزل إليها ونتأكد من تسميتها ورسالتها.
    await tester.scrollUntilVisible(
      find.text('فشل التنزيل'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('فشل التنزيل'), findsOneWidget);
    expect(find.text('انقطع الاتصال أثناء التنزيل'), findsOneWidget);
    expect(find.byTooltip('إعادة المحاولة'), findsOneWidget);
  });

  testWidgets('حذف الكل يفرّغ القائمة', (tester) async {
    final manager = DownloadManager(
      source: _SilentSource(),
      isSupported: false,
    );
    addTearDown(manager.dispose);
    await pumpPage(tester, manager);
    manager.seedDemoTasksForTest();
    await tester.pump();

    await tester.tap(find.text('حذف كل التنزيلات'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(manager.tasks, isEmpty);
    expect(find.text('لا تنزيلات بعد'), findsOneWidget);
  });
}
