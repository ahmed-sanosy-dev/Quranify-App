// تدقيق الإتاحة على بقية الشاشات (أذكار، مواقيت، تنزيلات، ختمة، بحث، قرّاء)
// بنفس أدوات Flutter: labeledTapTargetGuideline + androidTapTargetGuideline.
// بيطبع جدول PASS/FAIL ولا بيفشل البناء، عشان يبقى قياس قبل/بعد.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/components/reciter_picker.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/pages/downloads_page.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/services/notifications/notification_gateway_stub.dart';
import 'package:quran_fi/services/reminder_scheduler.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'helpers/fake_audio_handler.dart';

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

class _T extends PageManager {
  @override
  void init() {}
}

Future<void> audit(WidgetTester tester, String screen) async {
  final guidelines = <String, AccessibilityGuideline>{
    'tap-target-48': androidTapTargetGuideline,
    'labeled': labeledTapTargetGuideline,
  };
  for (final entry in guidelines.entries) {
    try {
      await expectLater(tester, meetsGuideline(entry.value));
      print('AUDIT $screen ${entry.key} PASS');
    } catch (e) {
      final text = e.toString();
      final items = 'SemanticsNode#'.allMatches(text).length;
      print('AUDIT $screen ${entry.key} FAIL items=$items');
      print(text.split('\n').take(10).join('\n'));
    }
  }
}

/// R5 (١٢ ديسمبر ٢٠٢٦): `labeledTapTargetGuideline` بيمسك العقدة اللي بلا
/// اسم، بس مش بيمسك الاسم المكرر («مواقيت الصلاة، مواقيت الصلاة»). الفحص ده
/// بيدوّر على أي عقدة تسميتها سطرين متساويين.
void auditNoDuplicateLabels(WidgetTester tester, String screen) {
  final root = tester.binding.pipelineOwner.semanticsOwner?.rootSemanticsNode;
  if (root == null) {
    print('AUDIT $screen duplicates NO-SEMANTICS');
    return;
  }
  var dup = 0;
  void walk(SemanticsNode n) {
    final label = n.getSemanticsData().label;
    if (label.isNotEmpty) {
      final parts = label.split('\n');
      if (parts.length > 1 && parts.toSet().length < parts.length) {
        dup++;
        print('AUDIT $screen duplicate "$label"');
      }
    }
    for (final c
        in n.debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)) {
      walk(c);
    }
  }

  walk(root);
  print('AUDIT $screen duplicates ${dup == 0 ? 'PASS' : 'FAIL items=$dup'}');
}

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }

  testWidgets('أذكار', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(const AzkarPage()));
    await settle(tester);
    await audit(tester, 'azkar');
    auditNoDuplicateLabels(tester, 'azkar');
  });

  testWidgets('مواقيت', (tester) async {
    await phone(tester);
    final settings = PrayerSettings();
    await tester.runAsync(settings.load);
    await tester.pumpWidget(host(PrayerTimesPage(
      settings: settings,
      now: DateTime(2026, 12, 10, 12),
    )));
    await settle(tester);
    await audit(tester, 'prayer');
    auditNoDuplicateLabels(tester, 'prayer');
  });

  testWidgets('تنزيلات', (tester) async {
    await phone(tester);
    final manager =
        DownloadManager(source: _SilentSource(), isSupported: false);
    addTearDown(manager.dispose);
    if (getIt.isRegistered<DownloadManager>()) {
      await getIt.unregister<DownloadManager>();
    }
    getIt.registerSingleton<DownloadManager>(manager);
    await tester.pumpWidget(host(const DownloadsPage()));
    await settle(tester);
    manager.seedDemoTasksForTest();
    await tester.pump();
    await audit(tester, 'downloads');
    auditNoDuplicateLabels(tester, 'downloads');
  });

  testWidgets('ختمة', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(
        KhatmaPage(store: KhatmaRunsStore(), now: DateTime(2026, 12, 10, 9))));
    await settle(tester);
    await audit(tester, 'khatma');
    auditNoDuplicateLabels(tester, 'khatma');
  });

  testWidgets('قرّاء', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(Scaffold(
      body: ReciterPickerDialog(
        reciters: <Recitator>[
          Recitator(id: 92, name: 'ياسر الدوسري'),
          Recitator(id: 0, name: 'مشاري العفاسي'),
          Recitator(id: 5, name: 'عبد الباسط عبد الصمد'),
        ],
        selectedId: 92,
        onPick: (_) {},
      ),
    )));
    await settle(tester);
    await audit(tester, 'reciters');
    auditNoDuplicateLabels(tester, 'reciters');
  });

  testWidgets('بحث', (tester) async {
    await phone(tester);
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _T());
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
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: const MyApp(),
    ));
    await settle(tester);
    final search = find.byIcon(Icons.search);
    if (search.evaluate().isEmpty) {
      print('AUDIT search NOT-MEASURED (مفيش أيقونة بحث)');
      return;
    }
    await tester.tap(search.first);
    await settle(tester);
    await audit(tester, 'search');
    auditNoDuplicateLabels(tester, 'search');
  });
}
