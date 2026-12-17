// بانر إذن الإشعارات: ألوانه من اللوحة وتباينه مقاس في الأربعة ثيمات.
//
// عيب ١٧ ديسمبر ٢٠٢٦: خلفيته كانت `surfaceContainerHighest` — دور **مش معرَّف**
// في `buildTarteelTheme`، فـFlutter رجّع الافتراضي (رمادي بنفسجي) بدل لون
// الهوية. الاختبار ده بيقيس من الألوان المحلولة في الشجرة.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/notification_permission_banner.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/themes/app_themes.dart';

class _NotificationsOffGateway
    implements NotificationGateway, NotificationPermissionProbe {
  @override
  Future<void> initialize() async {}
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<bool> canScheduleExact() async => true;
  @override
  Future<bool> requestExactAlarmsPermission() async => true;
  @override
  Future<bool> notificationsEnabled() async => false;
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

double _luminance(Color c) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

double contrast(Color a, Color b) {
  final l1 = _luminance(a), l2 = _luminance(b);
  final hi = math.max(l1, l2), lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  const line = 'الإشعارات مقفولة، فمش هيوصلك أذان ولا تذكير.';
  const action = 'افتح الإعدادات';

  for (final spec in kTarteelThemes) {
    testWidgets('تباين بانر الإشعارات ≥ ٤٫٥:١ — ${spec.nameAr}', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: spec.themeData,
        home: Scaffold(
          body: Column(children: [
            NotificationPermissionBanner(gateway: _NotificationsOffGateway()),
          ]),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text(line), findsOneWidget, reason: 'البانر ما ظهرش');

      final container = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(NotificationPermissionBanner),
              matching: find.byType(Container),
            )
            .first,
      );
      final bg = (container.decoration as BoxDecoration).color!;
      final text = tester
          .renderObject<RenderParagraph>(find.text(line).first)
          .text
          .style!
          .color!;
      final act = tester
          .renderObject<RenderParagraph>(find.text(action).first)
          .text
          .style!
          .color!;

      // ignore: avoid_print
      print('${spec.nameAr}: نص=${contrast(text, bg).toStringAsFixed(2)} '
          'زرار=${contrast(act, bg).toStringAsFixed(2)} خلفية=$bg');

      expect(contrast(text, bg), greaterThanOrEqualTo(4.5),
          reason: 'نص البانر — ${spec.nameAr}');
      expect(contrast(act, bg), greaterThanOrEqualTo(4.5),
          reason: 'نص زرار البانر — ${spec.nameAr}');
    });
  }
}
