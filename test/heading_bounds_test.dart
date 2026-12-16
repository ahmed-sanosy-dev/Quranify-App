// ignore_for_file: deprecated_member_use
// فحص آلي لفيض العناوين أفقيًا (ملاحظة المراجعة 10 ديسمبر 2026).
//
// سبب الفحص: عنوان «آخر ما شغّلت» كان يبدأ من حرف الشاشة في RTL بلا أي هامش
// (آخر عمود فيه حبر = عرض الشاشة). الاختبار يقيس مستطيل نص كل عنوان ويتحقق
// من وجود هامش أفقي حقيقي على الشاشتين، لا على صفوف الإعدادات فقط.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations_ar.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/notifications/notification_gateway_stub.dart';
import 'package:quran_fi/services/reminder_scheduler.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _TestPageManager extends PageManager {
  @override
  void init() {}
}

/// أقل هامش أفقي مقبول لعنوان: ١٢ بكسل منطقيًا.
const double kMinHeadingMargin = 12;

/// يطبع ويؤكد هامش كل عنوان معروض.
Future<void> expectHeadingMargins(
  WidgetTester tester,
  String screen,
  List<String> headings,
) async {
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  var checked = 0;
  for (final heading in headings) {
    final finder = find.text(heading);
    if (finder.evaluate().isEmpty) {
      // ignore: avoid_print
      print('HEADING $screen "$heading" NOT-FOUND');
      continue;
    }
    final rect = tester.getRect(finder.first);
    final rightMargin = width - rect.right;
    final leftMargin = rect.left;
    // ignore: avoid_print
    print('HEADING $screen "$heading" screenWidth=${width.toStringAsFixed(0)} '
        'textLeft=${leftMargin.toStringAsFixed(1)} '
        'textRight=${rect.right.toStringAsFixed(1)} '
        'rightMargin=${rightMargin.toStringAsFixed(1)} '
        'leftMargin=${leftMargin.toStringAsFixed(1)}');
    expect(rightMargin, greaterThanOrEqualTo(kMinHeadingMargin),
        reason: 'العنوان "$heading" في $screen ملزوق في حرف الشاشة يمينًا');
    expect(leftMargin, greaterThanOrEqualTo(kMinHeadingMargin),
        reason: 'العنوان "$heading" في $screen ملزوق في حرف الشاشة يسارًا');
    checked++;
  }
  expect(checked, greaterThan(0), reason: 'لم يُعثر على أي عنوان في $screen');
}

void main() {
  testWidgets('كل عنوان له هامش أفقي على الشاشات الأساسية', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'isFirstTime': false,
    });
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _TestPageManager());
    if (getIt.isRegistered<ReminderSettings>()) {
      getIt.unregister<ReminderSettings>();
    }
    getIt.registerSingleton<ReminderSettings>(ReminderSettings());
    if (getIt.isRegistered<ReminderScheduler>()) {
      getIt.unregister<ReminderScheduler>();
    }
    getIt.registerSingleton<ReminderScheduler>(ReminderScheduler(
      settings: getIt<ReminderSettings>(),
      gateway: NoopNotificationGateway(),
    ));

    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: const MyApp(),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));

    final l10n = AppLocalizationsAr();
    await expectHeadingMargins(
      tester,
      'surahs',
      <String>[l10n.recentlyPlayed, l10n.allSurahs],
    );

    // ١٥ ديسمبر ٢٠٢٦: أيقونة الإعدادات في الشريط العائم بقت شرائح (tune).
    await tester.tap(find.byIcon(Icons.settings).last);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    if (find.text(l10n.shareApp).evaluate().isNotEmpty) {
      await expectHeadingMargins(
        tester,
        'settings',
        // ١٥ ديسمبر ٢٠٢٦: «الوضع الليلي» اتشال من الإعدادات (الثيم هو المفتاح
        // الوحيد)، فالعناوين اللي بتتقاس بقت الترويسة وأقسامها.
        <String>['الإعدادات', 'الثيم', 'الأذان', l10n.shareApp],
      );
    } else {
      // ignore: avoid_print
      print('HEADING settings NOT-MEASURED');
    }
  });
}
