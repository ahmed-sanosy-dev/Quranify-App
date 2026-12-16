// عقد إشعار الأذان (سبِك): صوت واحد من الخدمة بـUSAGE_ALARM، قناة صامتة،
// إشعار مستمر فيه تلات أزرار، سطر وقت بيتحدّث كل ١٠ ثواني، وسحب الإشعار
// بيوقف الصوت.
//
// ١٥ ديسمبر ٢٠٢٦، قياس المحاكي: الإشعار اللي طلع كان إشعار قناة عادية —
// صوت نغمة النظام ~٩ ثواني، زر واحد، ومفيش خدمة ولا USAGE_ALARM. الاختبار ده
// بيثبّت كل بند من العقد في الملفات اللي بتتبني، وكل بند كان ناقص فعلًا.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String kKotlinDir = 'android/app/src/main/kotlin/com/tarteel/app';

String _read(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: 'الملف مش موجود: $path');
  return file.readAsStringSync();
}

void main() {
  test('قناة الأذان صامتة: الصوت ملك الخدمة', () {
    final gateway =
        _read('lib/services/notifications/notification_gateway_io.dart');
    final create = gateway.substring(gateway.indexOf('createChannel:'));
    // لحد نهاية الـlambda بتاع createChannel.
    final channel = create.substring(0, create.indexOf('\n      },'));
    expect(channel.contains('playSound: false'), isTrue,
        reason: 'قناة الأذان لازم تكون صامتة');
    expect(channel.contains('sound: null'), isTrue);
  });

  test('إشعار الأذان مفيش عليه صوت، وفيه إيقاف وفتح', () {
    final gateway =
        _read('lib/services/notifications/notification_gateway_io.dart');
    final details = gateway.substring(
        gateway.indexOf('NotificationDetails adhanNotificationDetails'));
    final body = details.substring(0, details.indexOf('iOS:'));
    expect(body.contains('playSound: false'), isTrue,
        reason: 'الإشعار نفسه ما يشغّلش صوت (الصوت من الخدمة)');
    expect(body.contains('sound: null'), isTrue);
    expect(body.contains("'إيقاف الأذان'"), isTrue);
    expect(body.contains("'فتح'"), isTrue);
  });

  test('إشعار الخدمة: كارت مخصّص بتلات أزرار، مستمر، وسحب = إيقاف', () {
    final service = _read('$kKotlinDir/AdhanPlaybackService.kt');
    final card = _read('android/app/src/main/res/layout/adhan_card.xml');
    // ١٦ ديسمبر ٢٠٢٦: MediaStyle كان بيعرض «Pause» واحدة بس في الدرج، فالكارت
    // بقى content view مخصّص، والنص بيتحط من الكود.
    // ١٦ ديسمبر ٢٠٢٦: كارت مضغوط للمطوي وكامل للمفصّل.
    expect(service.contains('.setCustomContentView(compact)'), isTrue);
    expect(service.contains('.setCustomBigContentView(card)'), isTrue);
    expect(service.contains('MediaStyle()'), isFalse,
        reason: 'قالب الوسائط بيعرض أزرار النقل بس');
    expect(card.contains('adhan_card_stop'), isTrue);
    expect(card.contains('adhan_card_mute'), isTrue);
    expect(card.contains('adhan_card_open'), isTrue);
    expect(service.contains('setOnClickPendingIntent(R.id.adhan_compact_stop'),
        isTrue);
    expect(service.contains('setOnClickPendingIntent(R.id.adhan_card_stop'),
        isTrue);
    expect(service.contains('setOnClickPendingIntent(R.id.adhan_compact_mute'),
        isTrue);
    expect(service.contains('setOnClickPendingIntent(R.id.adhan_card_mute'),
        isTrue);
    expect(service.contains('setOnClickPendingIntent(R.id.adhan_card_open'),
        isTrue);
    // النصوص في الكارت نفسه (RemoteViews)، والخدمة بتحط النص المتغيّر.
    expect(card.contains('إيقاف الأذان'), isTrue);
    expect(card.contains('كتم'), isTrue);
    expect(card.contains('"فتح"'), isTrue);
    expect(
        service.contains('"كتم"') || service.contains('"فتح الصوت"'), isTrue);
    expect(service.contains('"الأذان يُبثّ الآن"'), isTrue);
    expect(service.contains('.setOngoing(true)'), isTrue);
    expect(
        service.contains('.setDeleteIntent(servicePendingIntent(ACTION_STOP'),
        isTrue,
        reason: 'سحب الإشعار لازم يوقف الصوت');
  });

  test('الصوت بـUSAGE_ALARM من الخدمة', () {
    final service = _read('$kKotlinDir/AdhanPlaybackService.kt');
    expect(service.contains('AudioAttributes.USAGE_ALARM'), isTrue);
    expect(service.contains('CONTENT_TYPE_SONIFICATION'), isTrue);
  });

  test('سطر الوقت بيتحدّث كل ١٠ ثواني', () {
    final service = _read('$kKotlinDir/AdhanPlaybackService.kt');
    expect(service.contains('TICK_MS = 10_000L'), isTrue);
    expect(service.contains('postDelayed(tickRunnable, TICK_MS)'), isTrue);
    expect(service.contains('remainingText()'), isTrue);
    expect(service.contains('manager.notify(NOTIFICATION_ID'), isTrue,
        reason: 'التحديث لازم يوصل للإشعار نفسه');
  });

  test('لو النظام منع بدء الخدمة، فيه مسار كامل للمستخدم', () {
    final receiver = _read('$kKotlinDir/AdhanAlarmReceiver.kt');
    expect(receiver.contains('catch (error: Throwable)'), isTrue,
        reason: 'قيد بدء الخدمات بيرمي استثناء مش Exception عادي');
    expect(receiver.contains('AdhanFallbackNotification.show'), isTrue);
    expect(receiver.contains('"تشغيل الأذان"'), isTrue);
    expect(receiver.contains('PendingIntent.getForegroundService'), isTrue,
        reason: 'التشغيل من ضغطة المستخدم مسموح دايمًا');
  });

  test('الشاشة الكاملة معلنة والخدمة معلنة بنوعها', () {
    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    expect(manifest.contains('USE_FULL_SCREEN_INTENT'), isTrue);
    expect(manifest.contains('com.tarteel.app.AdhanPlaybackService'), isTrue);
    expect(manifest.contains('foregroundServiceType="mediaPlayback"'), isTrue);
  });

  test('القناة تفضل عالية الأهمية: صامتة بس مش مخفّضة', () {
    // ١٥ ديسمبر ٢٠٢٦: تصفير الصوت ما ينفعش يبقى تصفير الأهمية. قناة
    // IMPORTANCE_HIGH هي اللي بتخلي الكارت يطلع heads-up وبيقدر ياخد الشاشة
    // الكاملة؛ لو نزلت LOW الإشعار بيروح الدرج بهدوء — أسوأ من النغمة.
    final gateway =
        _read('lib/services/notifications/notification_gateway_io.dart');
    final create = gateway.substring(gateway.indexOf('createChannel:'));
    final channel = create.substring(0, create.indexOf('\n      },'));
    expect(channel.contains('importance: Importance.high'), isTrue,
        reason: 'أهمية القناة لازم تفضل عالية');
    expect(channel.contains('playSound: false'), isTrue);
  });
}
