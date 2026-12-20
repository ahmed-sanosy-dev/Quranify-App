// حراسة القطع الأصلية لتشغيل الأذان (Kotlin + المانيفست).
//
// مفيش بناء أندرويد هنا، فالاختبار بيحرس وجود العقد المتفق عليه في المصدر:
// الخدمة بنوع mediaPlayback، الصوت على ستريم المنبّه، الإيقاف عند النهاية،
// إيقاف عند سحب الإشعار، وإلغاء الإشعار — بدل ما يدّعي إنه قاسها على جهاز.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifest =
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  final service = File(
    'android/app/src/main/kotlin/com/tarteel/app/AdhanPlaybackService.kt',
  ).readAsStringSync();
  final receiver = File(
    'android/app/src/main/kotlin/com/tarteel/app/AdhanAlarmReceiver.kt',
  ).readAsStringSync();
  final alarms = File(
    'android/app/src/main/kotlin/com/tarteel/app/AdhanAlarms.kt',
  ).readAsStringSync();

  test('الخدمة معلنة بنوع mediaPlayback والمستقبِل غير مُصدَّر', () {
    expect(manifest.contains('com.tarteel.app.AdhanPlaybackService'), isTrue);
    expect(
      manifest.contains('android:foregroundServiceType="mediaPlayback"'),
      isTrue,
    );
    expect(manifest.contains('com.tarteel.app.AdhanAlarmReceiver'), isTrue);
    // المستقبِل مش مُصدَّر: محدش من برّه التطبيق يقدر يشغّله.
    final receiverBlock = manifest.substring(
      manifest.indexOf('com.tarteel.app.AdhanAlarmReceiver') - 200,
      manifest.indexOf('com.tarteel.app.AdhanAlarmReceiver') + 200,
    );
    expect(receiverBlock.contains('android:exported="false"'), isTrue);
  });

  test('الصوت على ستريم المنبّه مش الوسائط', () {
    expect(service.contains('AudioAttributes.USAGE_ALARM'), isTrue);
    expect(
        service.contains('AudioAttributes.CONTENT_TYPE_SONIFICATION'), isTrue);
    expect(service.contains('AudioAttributes.USAGE_MEDIA'), isFalse);
  });

  test('الخدمة بتاخد تركيز الصوت وبترجّعه، ومش بتفضل بعد ما تخلص', () {
    // ملاحظة المراجعة ١٦ ديسمبر: خدمة شغالة على قناة صامتة من غير تركيز صوت
    // بتبان من برّه زي قناة من غير صوت بالظبط.
    expect(service.contains('requestAudioFocus'), isTrue);
    expect(service.contains('AudioManager.AUDIOFOCUS_GAIN_TRANSIENT'), isTrue);
    expect(service.contains('USAGE_ALARM'), isTrue);
    expect(service.contains('abandonAudioFocusRequest'), isTrue);
    expect(service.contains('AUDIOFOCUS_LOSS'), isTrue,
        reason: 'لو حد تاني واخد التركيز (مكالمة) الخدمة تقف');
    // إعادة تشغيل الخدمة بعد ما العمل خلص ما تعلّقش إشعار من غير صوت.
    expect(service.contains('restart with nothing to play, stopping'), isTrue);
    expect(service.contains('return START_NOT_STICKY'), isTrue);
  });

  test('نهاية الأذان وسحب الإشعار بيوقفوا الخدمة', () {
    // نهاية الملف.
    expect(service.contains('setOnCompletionListener'), isTrue);
    expect(service.contains('stopSelf()'), isTrue);
    // سحب الإشعار = إيقاف الصوت (إشعار مختفي وصوت شغال = عطل).
    expect(service.contains('setDeleteIntent'), isTrue);
    expect(service.contains('stopForeground(STOP_FOREGROUND_REMOVE)'), isTrue);
  });

  test('الإشعار مابيحطش subText — اسم التطبيق بيتطبع مرة واحدة في الهيدر', () {
    // ١٦ ديسمبر ٢٠٢٦، مقاس بـ`dumpsys notification --noredact` على f1178285:
    // كارت الأذان كان `android.subText = «ترتيل»`، فالهيدر على شاشة القفل
    // بيطبع «ترتيل • ترتيل • now». إشعار الورد `subText = null` فبيطلع نضيف.
    expect(service.contains('.setSubText('), isFalse,
        reason: 'subText رجع لكارت الأذان — الاسم هيتطبع مرتين');
  });

  test('الإشعار كارت مخصّص على قناة عالية صامتة', () {
    // ١٦ ديسمبر ٢٠٢٦: MediaStyle بيعرض زرار «Pause» واحد بس، فالمستخدم كان
    // بيشوف مشغّل ميديا بدل الكارت. الكارت بقى content view مخصّص.
    expect(service.contains('MediaStyle()'), isFalse);
    // ١٦ ديسمبر ٢٠٢٦: المطوي = كارت مضغوط (≤٦٤dp) والمفصّل = الكارت الكامل.
    // قبل كده الاتنين كانوا الكارت الكامل، فالنظام كان بيرجع لقالبه على شاشة
    // القفل ويسيب «إيقاف» و«كتم» بره الشاشة.
    expect(service.contains('.setCustomContentView(compact)'), isTrue);
    expect(service.contains('.setCustomBigContentView(card)'), isTrue);
    // ١٥ ديسمبر ٢٠٢٦: القناة كانت IMPORTANCE_LOW، فكارت الأذان كان بينزل
    // للسحب بهدوء بدل ما يطلع في وش المستخدم. الأهمية عالية، والصوت مقفول
    // لأن المشغّل هو اللي بيشغّل الأذان.
    expect(service.contains('NotificationManager.IMPORTANCE_HIGH'), isTrue);
    expect(service.contains('NotificationManager.IMPORTANCE_LOW'), isFalse);
    expect(service.contains('setSound(null, null)'), isTrue);
    // ١٦ ديسمبر ٢٠٢٦: الكارت كان من غير خلفية، فالنص الكريمي وقع على سطح
    // الإشعار الأبيض. الخلفية والألوان من الثيم المختار.
    // خلفية مستديرة بحد رفيع من drawable الثيم، مش لون مربّع.
    expect(
        service.contains('setBackgroundResource", cardBackground()'), isTrue);
    expect(service.contains('R.drawable.adhan_card_bg_parchment'), isTrue);
    final cardBg =
        File('android/app/src/main/res/drawable/adhan_card_bg_parchment.xml')
            .readAsStringSync();
    expect(cardBg.contains('android:radius="26dp"'), isTrue);
    expect(cardBg.contains('<stroke'), isTrue,
        reason: 'كريمي على سطح أبيض محتاج حد عشان يبان');
    // ١٦ ديسمبر ٢٠٢٦: الكارت مابقاش بيرسم أزرار (التحكم بقى أفعال إشعار)،
    // فخلفيات الأزرار الخاصة بالثيم اتشالت مع الأزرار.
    expect(service.contains('cardStopBackground()'), isFalse,
        reason: 'خلفية زرار الإيقاف لسه في الخدمة من غير زرار');
    expect(service.contains('R.drawable.adhan_card_stop_parchment'), isFalse);
    expect(service.contains('setTextColor(R.id.adhan_card_title, theme.text)'),
        isTrue);
    // ١٦ ديسمبر ٢٠٢٦: مجموعة تحكم واحدة — أفعال الإشعار. الكارت مابقاش
    // بيرسم أزرار، فمفيش تكرار ومفيش سطح بيقع يرسمها.
    expect(service.contains('.addAction('), isTrue,
        reason: 'التحكم لازم يبقى أفعال إشعار عشان شاشة القفل ترسمها');
    // ١٦ ديسمبر ٢٠٢٦: أندرويد ١٢+ بيعيد قولبة الإشعار، وview مخصّص من غير
    // عنوان ونص بيسيب صف فاضي — الحقول القياسية والـstyle موجودين.
    expect(service.contains('.setContentTitle(notificationTitle())'), isTrue);
    expect(service.contains('.setContentText('), isTrue);
    expect(service.contains('remainingText()'), isTrue);
    expect(service.contains('DecoratedCustomViewStyle()'), isTrue);
    // الكارت للقراءة: مفيش أزرار جوّاه.
    final card = File('android/app/src/main/res/layout/adhan_card.xml')
        .readAsStringSync();
    expect(card.contains('adhan_card_stop'), isFalse);
    expect(card.contains('adhan_card_mute'), isFalse);
    expect(card.contains('adhan_card_open'), isFalse);
    // كتم بيسكت الصوت ويسيب الكارت (مش إيقاف تاني).
    expect(service.contains('"مكتوم · "'), isTrue);
    expect(service.contains('refreshNotification()\n        notifyState()'),
        isTrue);
    // ١٦ ديسمبر ٢٠٢٦: القناة كانت بتتشال بعد كل أذان (mDeleted=true)،
    // فتضيع إعدادات المستخدم فيها. الحذف للقناة القديمة بس، مرة واحدة.
    expect(service.contains('deleteNotificationChannel(CHANNEL_ID)'), isFalse,
        reason: 'قناة التشغيل ما تتشالش أبدًا بعد إنشائها');
    expect(service.contains('LEGACY_CHANNEL_IDS'), isTrue);
    // الظهور على شاشة القفل: الكارت وزرار الإيقاف متاحين من غير فتح القفل.
    expect(
        service
            .contains('lockscreenVisibility = Notification.VISIBILITY_PUBLIC'),
        isTrue);
  });

  test('معرّفات الأذان متطابقة بين Dart والـnative (المسح الكامل بيعتمد عليها)',
      () {
    final dart = File('lib/services/adhan_scheduler.dart').readAsStringSync();
    final kotlin =
        File('android/app/src/main/kotlin/com/tarteel/app/AdhanAlarms.kt')
            .readAsStringSync();
    expect(dart.contains('idBase = 5100'), isTrue);
    expect(kotlin.contains('ID_BASE = 5100'), isTrue);
    expect(kotlin.contains('fun cancelAll('), isTrue);
  });

  test('الجدولة على AlarmManager: دقيقة لو الإذن موجود، وغير دقيقة لو مرفوض', () {
    expect(alarms.contains('setExactAndAllowWhileIdle'), isTrue);
    expect(alarms.contains('canScheduleExactAlarms'), isTrue);
    // قرار ٢٠ ديسمبر ٢٠٢٦ (بدّل سياسة ١٥ ديسمبر): الإذن مرفوض ⇒ منبّه غير
    // دقيق بدل ما الأذان يقف خالص، والواجهة بتقول إنه ممكن يتأخر. المسار
    // لازم يكون موجود باسمه الصريح، ومش نفس مسار الإذن الممنوح.
    expect(alarms.contains('fun scheduleInexact('), isTrue);
    expect(alarms.contains('setAndAllowWhileIdle'), isTrue);
    // USE_EXACT_ALARM محصورة على تطبيقات المنبّه والساعة: ممنوعة عندنا.
    expect(manifest.contains('USE_EXACT_ALARM'), isFalse);
    expect(manifest.contains('SCHEDULE_EXACT_ALARM'), isTrue);
  });

  test('المستقبِل بيبدأ الخدمة، ولو النظام منعه بيعرض مسار بديل', () {
    // ١٦ ديسمبر ٢٠٢٦: اسم الصلاة واسم التسجيل بيمشوا مع البدء كمان.
    expect(
        receiver.contains(
            'AdhanPlaybackService.start(context, resource, prayer, recording)'),
        isTrue);
    // ١٥ ديسمبر ٢٠٢٦: قيد بدء الخدمات من الخلفية بيرمي Throwable مش Exception،
    // والقناة بقت صامتة فبلع الخطأ = أذان ضايع. بقى فيه إشعار بديل.
    expect(receiver.contains('catch (error: Throwable)'), isTrue);
    expect(receiver.contains('AdhanFallbackNotification.show'), isTrue);
  });
}
