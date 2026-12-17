// كارت «الأذان مش هيرنّ في وقته»: ألوانه من اللوحة، تباينه مقاس، وهو في
// التخطيط مش فوق المحتوى.
//
// عيب ١٧ ديسمبر ٢٠٢٦ (قياس على test27): كان SnackBar بخلفية `#EDE6D8` (دور
// `inverseSurface` الافتراضي، مش من اللوحة) ونص زرار `#9BB0AA` عليها بتباين
// **١٫٨٤:١**، وبيغطي ٦٨٪ من صف «البقرة». الاختبار ده بيقيس النسب من الألوان
// المحلولة فعليًا في الشجرة، مش من ثوابت مكتوبة هنا.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/adhan_exact_banner.dart';
import 'package:quran_fi/services/adhan_permission_notice.dart';
import 'package:quran_fi/services/notification_permission.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DeniedGateway implements NotificationGateway {
  _DeniedGateway({this.grantOnRequest = false});

  final bool grantOnRequest;
  int exactRequests = 0;

  @override
  Future<void> initialize() async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<bool> canScheduleExact() async => false;
  @override
  Future<bool> requestExactAlarmsPermission() async {
    exactRequests++;
    return grantOnRequest;
  }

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

/// إشعارات مقفولة كمان: بانر الإشعارات بياخد الأولوية، فبانر الأذان يختفي.
class _NotificationsOffGateway extends _DeniedGateway
    implements NotificationPermissionProbe {
  @override
  Future<bool> notificationsEnabled() async => false;
}

class _GrantedGateway extends _DeniedGateway {
  @override
  Future<bool> canScheduleExact() async => true;
}

/// نسبة التباين بنفس معادلة WCAG: (L1 + 0.05) / (L2 + 0.05).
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

Color _paragraphColor(WidgetTester tester, String text) {
  final paragraph =
      tester.renderObject<RenderParagraph>(find.text(text).first);
  final color = paragraph.text.style?.color;
  expect(color, isNotNull, reason: 'لون النص لازم يكون محلول في الشجرة');
  return color!;
}

Color _cardBackground(WidgetTester tester) {
  final container = tester.widget<Container>(
    find
        .descendant(
          of: find.byType(AdhanExactBanner),
          matching: find.byType(Container),
        )
        .first,
  );
  final decoration = container.decoration as BoxDecoration?;
  expect(decoration?.color, isNotNull, reason: 'خلفية الكارت لازم تكون لون صريح');
  return decoration!.color!;
}

Future<PrayerSettings> _adhanOn() async {
  final settings = PrayerSettings();
  await settings.load();
  await settings.setEnabled(PrayerName.fajr, true);
  return settings;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final spec in kTarteelThemes) {
    testWidgets('تباين الكارت ≥ ٤٫٥:١ — ${spec.nameAr}', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(
        theme: spec.themeData,
        home: Scaffold(
          body: Column(children: [
            AdhanExactBanner(
              settings: await _adhanOn(),
              gateway: _DeniedGateway(),
            ),
          ]),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text(AdhanPermissionNotice.line), findsOneWidget);

      final bg = _cardBackground(tester);
      final title = _paragraphColor(tester, AdhanPermissionNotice.line);
      final action = _paragraphColor(tester, AdhanPermissionNotice.action);

      final titleRatio = contrast(title, bg);
      final actionRatio = contrast(action, bg);
      // ignore: avoid_print
      print('${spec.nameAr}: عنوان=${titleRatio.toStringAsFixed(2)} '
          'زرار=${actionRatio.toStringAsFixed(2)}');

      expect(titleRatio, greaterThanOrEqualTo(4.5),
          reason: 'نص العنوان لازم يعدّي ٤٫٥:١ — ${spec.nameAr}');
      expect(actionRatio, greaterThanOrEqualTo(4.5),
          reason: 'نص الزرار لازم يعدّي ٤٫٥:١ — ${spec.nameAr}');
    });
  }

  testWidgets('الكارت في التخطيط: بيدفع اللي بعده لتحت', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: kMihrabTheme.themeData,
      home: Scaffold(
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdhanExactBanner(settings: await _adhanOn(), gateway: _DeniedGateway()),
            const SizedBox(height: 200, child: Text('محتوى')),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final banner = tester.getRect(find.byType(AdhanExactBanner));
    final content = tester.getRect(find.text('محتوى'));
    expect(content.top, greaterThanOrEqualTo(banner.bottom - 0.5),
        reason: 'المحتوى لازم يبدأ بعد الكارت، مش تحته');
  });

  testWidgets('زرار الإغلاق بيخفيه وبيسجّل إن المستخدم شافه', (tester) async {
    final settings = await _adhanOn();
    await tester.pumpWidget(MaterialApp(
      theme: kMihrabTheme.themeData,
      home: Scaffold(
        body: Column(children: [
          AdhanExactBanner(settings: settings, gateway: _DeniedGateway()),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(AdhanPermissionNotice.line), findsOneWidget);

    await tester.tap(find.byTooltip('إغلاق'));
    await tester.pumpAndSettle();

    expect(find.text(AdhanPermissionNotice.line), findsNothing);
    expect(
      await AdhanPermissionNotice.shouldShow(
          settings: settings, gateway: _DeniedGateway()),
      isFalse,
      reason: 'قفله ⇒ ما يرجعش غير لما يلمس إعداد الأذان',
    );
  });

  testWidgets('الإذن ممنوح ⇒ مفيش كارت أصلًا', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: kMihrabTheme.themeData,
      home: Scaffold(
        body: Column(children: [
          AdhanExactBanner(settings: await _adhanOn(), gateway: _GrantedGateway()),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(AdhanPermissionNotice.line), findsNothing);
  });

  testWidgets('إشعارات مقفولة ⇒ بانر الإشعارات بياخد الأولوية وبانر الأذان يختفي',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: kMihrabTheme.themeData,
      home: Scaffold(
        body: Column(children: [
          AdhanExactBanner(
            settings: await _adhanOn(),
            gateway: _NotificationsOffGateway(),
          ),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(AdhanPermissionNotice.line), findsNothing,
        reason: 'مش هنكدّس تحذيرين فوق بعض على أول تشغيل');
  });

  testWidgets('مفيش صلاة مفعّلة ⇒ مفيش كارت', (tester) async {
    final settings = PrayerSettings();
    await settings.load();
    await tester.pumpWidget(MaterialApp(
      theme: kMihrabTheme.themeData,
      home: Scaffold(
        body: Column(children: [
          AdhanExactBanner(settings: settings, gateway: _DeniedGateway()),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text(AdhanPermissionNotice.line), findsNothing);
  });
}
