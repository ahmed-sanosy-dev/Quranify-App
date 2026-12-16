// عميل خدمة الأذان وجدولة المنبّهات: الشكل اللي بيوصل للـKotlin بالظبط.
//
// الخدمة هي المصدر الوحيد للصوت، فالمهم هنا إن النداءات تطلع بالمعاملات
// الصح: اسم الملف، المعرّف، والوقت بالمللي ثانية.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/adhan_alarms.dart';
import 'package:quran_fi/services/adhan_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;
  late bool exactAllowed;

  setUp(() {
    calls = <MethodCall>[];
    exactAllowed = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel(AdhanPlayer.channelName),
      (call) async {
        calls.add(call);
        return true;
      },
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel(AdhanAlarms.channelName),
      (call) async {
        calls.add(call);
        if (call.method == 'canScheduleExact') return exactAllowed;
        return true;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel(AdhanPlayer.channelName), null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel(AdhanAlarms.channelName), null);
  });

  test('التشغيل بيروح للخدمة باسم الملف', () async {
    final player = AdhanPlayer();
    await player.start('adhan_makkah');

    expect(calls.single.method, 'start');
    expect(
        calls.single.arguments, <String, Object?>{'resource': 'adhan_makkah'});
    expect(player.resource, 'adhan_makkah');
    expect(player.isMuted, isFalse);
  });

  test('الكتم والإيقاف بينادوا الخدمة، والإيقاف بيفضّي الحالة', () async {
    final player = AdhanPlayer();
    await player.start('adhan_makkah');
    await player.mute();
    expect(calls.last.method, 'mute');
    expect(player.isMuted, isTrue);

    await player.stop();
    expect(calls.last.method, 'stop');
    expect(player.resource, isNull);
    expect(player.isMuted, isFalse);
  });

  test('الجدولة بتبعت المعرّف والوقت بالمللي واسم الملف واسم الصلاة', () async {
    final alarms = AdhanAlarms();
    final at = DateTime(2026, 12, 15, 18, 42);
    await alarms.schedule(
      id: 5107,
      at: at,
      rawResource: 'adhan_madinah',
      prayer: 'المغرب',
    );

    final call = calls.single;
    expect(call.method, 'schedule');
    final args = call.arguments as Map<Object?, Object?>;
    expect(args['id'], 5107);
    expect(args['atMillis'], at.millisecondsSinceEpoch);
    expect(args['resource'], 'adhan_madinah');
    // اسم الصلاة لازم يمشي مع المنبّه: الإشعار بيقوله للمستخدم.
    expect(args['prayer'], 'المغرب');
  });

  test('الإلغاء بيبعت المعرّف', () async {
    final alarms = AdhanAlarms();
    await alarms.cancel(5107);
    expect(calls.single.method, 'cancel');
    expect((calls.single.arguments as Map<Object?, Object?>)['id'], 5107);
  });

  test('حالة إذن المنبّهات الدقيقة بتترجع زي ما الخدمة قالت', () async {
    final alarms = AdhanAlarms();
    expect(await alarms.canScheduleExact(), isTrue);
    exactAllowed = false;
    expect(await alarms.canScheduleExact(), isFalse);
  });
}
