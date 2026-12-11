// زر «تذكير جديد» مسطح بلا ظل.
// سبب الفحص (١٠ ديسمبر ٢٠٢٦): الـFAB الافتراضي elevation 6، وكان الظل الوحيد
// في تطبيق كل أزراره وكروته مسطحة، فطلع مستطيل أسود ورا الزر في الصور.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:quran_fi/pages/reminders_page.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/reminder_plan.dart';
import 'package:quran_fi/services/reminder_planner.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _QuietGateway implements NotificationGateway {
  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<bool> requestExactAlarmsPermission() async => true;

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
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {}

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAll() async {}
}

void main() {
  test('ثيم الزر العائم مسطح بلا ظل في كل حالاته', () {
    final theme = buildTarteelTheme(
      palette: TarteelTokens.dark,
      brightness: Brightness.dark,
    );
    final fab = theme.floatingActionButtonTheme;
    expect(fab.elevation, 0);
    expect(fab.focusElevation, 0);
    expect(fab.hoverElevation, 0);
    expect(fab.highlightElevation, 0);
    expect(fab.disabledElevation, 0);
  });

  testWidgets('زر «تذكير جديد» في شاشة التذكيرات بلا ظل',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (GetIt.instance.isRegistered<ReminderPlan>()) {
      GetIt.instance.unregister<ReminderPlan>();
    }
    if (GetIt.instance.isRegistered<ReminderPlanner>()) {
      GetIt.instance.unregister<ReminderPlanner>();
    }
    final plan = ReminderPlan();
    GetIt.instance.registerSingleton<ReminderPlan>(plan);
    GetIt.instance.registerSingleton<ReminderPlanner>(
        ReminderPlanner(plan: plan, gateway: _QuietGateway()));

    await tester.pumpWidget(MaterialApp(
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: const RemindersPage(),
    ));
    // بدون pumpAndSettle: مؤشر التحميل بيلف بلا توقف.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final fab = find.byType(FloatingActionButton);
    expect(fab, findsOneWidget);
    final material = tester.widget<Material>(
      find.descendant(of: fab, matching: find.byType(Material)).first,
    );
    expect(material.elevation, 0);
  });
}
