// R3-٢: إذن المنبّهات الدقيقة (SCHEDULE_EXACT_ALARM).
//
// الاختبار على مستوى البوابة الحقيقية (LocalNotificationGateway) مع قناة
// flutter_local_notifications مزيّفة، فبيتحقق من وضع الجدولة الفعلي اللي
// بيوصل للمنصة، مش من سياسة داخلية.
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/notifications/notification_gateway_io.dart';

const MethodChannel _channel =
    MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;
  late bool exactAllowed;
  late bool throwOnExact;

  setUp(() {
    // الاختبار بيشتغل بلا منصة حقيقية، فبنسجّل تنفيذ أندرويد بنفسه حتى تمر
    // كل النداءات على قناة الطريقة المزيّفة تحت.
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    calls = <MethodCall>[];
    exactAllowed = false;
    throwOnExact = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (MethodCall call) async {
      calls.add(call);
      switch (call.method) {
        case 'initialize':
          return true;
        case 'canScheduleExactNotifications':
          return exactAllowed;
        case 'requestExactAlarmsPermission':
          return exactAllowed;
        case 'zonedSchedule':
          final specifics =
              (call.arguments as Map)['platformSpecifics'] as Map;
          if (throwOnExact &&
              specifics['scheduleMode'] == 'exactAllowWhileIdle') {
            throw PlatformException(code: 'exact_alarms_not_permitted');
          }
          return null;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  String? lastScheduleMode() {
    final zoned = calls.where((call) => call.method == 'zonedSchedule').toList();
    if (zoned.isEmpty) return null;
    final specifics =
        (zoned.last.arguments as Map)['platformSpecifics'] as Map;
    return specifics['scheduleMode'] as String?;
  }

  test('R3-٢: رفض إذن المنبّهات الدقيقة = جدولة غير دقيقة بلا استثناء', () async {
    exactAllowed = false;
    final gateway = LocalNotificationGateway();

    expect(await gateway.canScheduleExact(), isFalse);

    await gateway.scheduleAt(
      id: 5101,
      at: DateTime.now().add(const Duration(minutes: 5)),
      title: 'أذان الفجر',
      body: 'الفجر · ٥:١٢ ص',
      soundResource: 'tone_soft',
    );

    expect(lastScheduleMode(), 'inexactAllowWhileIdle');
  });

  test('R3-٢: الإذن متاح = جدولة دقيقة', () async {
    exactAllowed = true;
    final gateway = LocalNotificationGateway();

    expect(await gateway.canScheduleExact(), isTrue);

    await gateway.scheduleAt(
      id: 5102,
      at: DateTime.now().add(const Duration(minutes: 5)),
      title: 'أذان الظهر',
      body: 'الظهر · ١١:٥٤ ص',
    );

    expect(lastScheduleMode(), 'exactAllowWhileIdle');
  });

  test('R3-٢: الإذن اتسحب بين السؤال والجدولة = مسار احتياطي غير دقيق',
      () async {
    exactAllowed = true;
    throwOnExact = true;
    final gateway = LocalNotificationGateway();

    await expectLater(
      gateway.scheduleAt(
        id: 5103,
        at: DateTime.now().add(const Duration(minutes: 5)),
        title: 'أذان العصر',
        body: 'العصر · ٣:١٠ م',
      ),
      completes,
    );

    final modes = calls
        .where((call) => call.method == 'zonedSchedule')
        .map((call) =>
            ((call.arguments as Map)['platformSpecifics'] as Map)['scheduleMode'])
        .toList();
    // محاولة دقيقة، وبعدها احتياطية غير دقيقة.
    expect(modes, <String>['exactAllowWhileIdle', 'inexactAllowWhileIdle']);
    expect(await gateway.canScheduleExact(), isTrue);
  });

  test('R3-٢: طلب الإذن بيرجع قرار النظام', () async {
    exactAllowed = false;
    final gateway = LocalNotificationGateway();
    expect(await gateway.requestExactAlarmsPermission(), isFalse);

    exactAllowed = true;
    expect(await gateway.requestExactAlarmsPermission(), isTrue);
  });

  test('R3-٢: التذكير اليومي بيستخدم وضع الجدولة الصح', () async {
    exactAllowed = false;
    final gateway = LocalNotificationGateway();
    await gateway.scheduleDaily(
      hour: 6,
      minute: 30,
      title: 'تذكير الورد',
      body: 'اقرأ وردك',
    );
    expect(lastScheduleMode(), 'inexactAllowWhileIdle');

    exactAllowed = true;
    await gateway.scheduleDaily(
      hour: 6,
      minute: 30,
      title: 'تذكير الورد',
      body: 'اقرأ وردك',
    );
    expect(lastScheduleMode(), 'exactAllowWhileIdle');
  });

  test('R3-٢: الوضع المستخدم في الجدولة من النوع الصحيح', () {
    // حماية من تغيير أسماء القيم في الحزمة: الاسم هو اللي بيوصل للمنصة.
    expect(AndroidScheduleMode.exactAllowWhileIdle.name, 'exactAllowWhileIdle');
    expect(
        AndroidScheduleMode.inexactAllowWhileIdle.name, 'inexactAllowWhileIdle');
  });
}
