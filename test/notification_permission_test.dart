// إذن الإشعارات: فحص عند الفتح، طلب مرة واحدة، وسطر واضح في الرئيسية.
//
// عيب (١٧ ديسمبر ٢٠٢٦، أحمد): «التطبيق مبعتش إشعار صلاة ولا أي إشعار». الإذن
// كان بيتطلب بس عند تفعيل أذان صلاة، ومفيش فحص عند فتح التطبيق.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/notification_permission_banner.dart';
import 'package:quran_fi/services/notification_permission.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// بوابة بتقلّد إذن الإشعارات وبتسجّل الطلبات.
class _FakeGateway implements NotificationGateway, NotificationPermissionProbe {
  _FakeGateway({this.allowed = false});

  bool allowed;
  int requests = 0;

  @override
  Future<bool> notificationsEnabled() async => allowed;

  @override
  Future<bool> requestPermission() async {
    requests++;
    return allowed;
  }

  @override
  Future<void> initialize() async {}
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

Widget host(Widget child) => MaterialApp(
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: Scaffold(body: child),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('نص البانر', () {
    test('مقفول ⇒ سطر واضح، ممنوح أو لسه بنسأل ⇒ مفيش', () {
      expect(notificationBannerText(NotificationPermissionState.denied),
          contains('الإشعارات مقفولة'));
      expect(
          notificationBannerText(NotificationPermissionState.granted), isNull);
      expect(
          notificationBannerText(NotificationPermissionState.unknown), isNull);
    });
  });

  group('طلب الإذن مرة واحدة', () {
    test('ممنوح خلاص ⇒ مفيش طلب', () async {
      final gateway = _FakeGateway(allowed: true);
      expect(await NotificationPermissionGate().maybeRequest(gateway), isTrue);
      expect(gateway.requests, 0);
    });

    test('مقفول وأول مرة ⇒ بيطلب مرة واحدة، وتاني مرة لأ', () async {
      final gateway = _FakeGateway();
      final gate = NotificationPermissionGate();

      expect(await gate.maybeRequest(gateway), isFalse);
      expect(gateway.requests, 1);

      expect(await gate.maybeRequest(gateway), isFalse);
      expect(gateway.requests, 1, reason: 'ما نزعّجش المستخدم كل فتح');
    });
  });

  group('البانر في الرئيسية', () {
    testWidgets('مقفول ⇒ السطر والزرار ظاهرين', (tester) async {
      await tester.pumpWidget(
          host(NotificationPermissionBanner(gateway: _FakeGateway())));
      await tester.pumpAndSettle();

      expect(find.textContaining('الإشعارات مقفولة'), findsOneWidget);
      expect(find.text('افتح الإعدادات'), findsOneWidget);
    });

    testWidgets('ممنوح ⇒ مفيش أي حاجة على الشاشة', (tester) async {
      await tester.pumpWidget(host(
          NotificationPermissionBanner(gateway: _FakeGateway(allowed: true))));
      await tester.pumpAndSettle();

      expect(find.textContaining('الإشعارات مقفولة'), findsNothing);
      expect(find.text('افتح الإعدادات'), findsNothing);
    });
  });
}
