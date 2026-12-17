// ١٧ ديسمبر ٢٠٢٦: شاشة الإعدادات كانت **بتقول** «الإشعارات مقفولة من إعدادات
// النظام، فالتذكير مش هيوصل» في سناك بار — ومفيش قدام المستخدم زرار. يعني
// التطبيق بيقول له إن فيه مشكلة ويسيبه يقفل الشاشة.
//
// المكوّن `NotificationPermissionBanner` كان مكتوب من قبل **ومحدش ركّبه**.
// الاختبار ده بيثبت إنه بقى على الشاشة، وبيظهر لما الإذن مقفول بس.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/services/notification_permission.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _T extends PageManager {
  @override
  void init() {}
}

class _Gateway implements NotificationGateway, NotificationPermissionProbe {
  _Gateway({required this.enabled});
  final bool enabled;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> notificationsEnabled() async => enabled;

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<bool> requestExactAlarmsPermission() async => true;

  @override
  Future<bool> requestPermission() async => enabled;

  @override
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {}

  @override
  Future<void> scheduleDaily({
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {}

  @override
  Future<void> scheduleWeekly({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    Set<int> weekdays = const <int>{},
  }) async {}

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAll() async {}
}

Future<void> _pump(WidgetTester tester, NotificationGateway gateway) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
  getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
  if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
  getIt.registerLazySingleton<PageManager>(() => _T());
  if (!getIt.isRegistered<ReminderSettings>()) {
    getIt.registerSingleton<ReminderSettings>(ReminderSettings());
  }
  if (getIt.isRegistered<NotificationGateway>()) {
    getIt.unregister<NotificationGateway>();
  }
  getIt.registerSingleton<NotificationGateway>(gateway);

  final themeProvider = ThemeProvider();
  await tester.runAsync(themeProvider.init);

  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
      ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: kWaraqTheme.themeData,
      home: const Scaffold(body: SettingsPage()),
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('الإذن مقفول: الإعدادات بتوري زرار يفتح إعدادات النظام',
      (tester) async {
    await _pump(tester, _Gateway(enabled: false));
    expect(find.text('افتح الإعدادات'), findsOneWidget,
        reason: 'مفيش زرار يفتح إعدادات النظام');
    expect(
        find.textContaining('الإشعارات مقفولة', findRichText: true), findsWidgets,
        reason: 'مفيش سطر بيقول للمستخدم إن الإشعارات مقفولة');
  });

  testWidgets('الإذن مفتوح: مفيش سطر تحذير', (tester) async {
    await _pump(tester, _Gateway(enabled: true));
    expect(find.text('افتح الإعدادات'), findsNothing);
  });
}
