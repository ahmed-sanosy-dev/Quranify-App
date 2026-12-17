// ١٧ ديسمبر ٢٠٢٦ — بوابة: كل إشعار في الكود لازم يمرّر أيقونة صريحة.
//
// السبب: `ic_launcher_monochrome` مش أيقونة إشعار — هي طبقة `<monochrome>`
// جوه adaptive icon. مقاسها 432×432 والحبر في شريط 264×82 بس، فلما تتصغّر
// لـ24dp بتطلع شريحة مسطحة (مقيسة على الجهاز: #E2E2E2 · ~٣٩×١٢ بكسل).
//
// والأخطر إن `flutter_local_notifications` **بيسكت**: لما مفيش `icon` بيرجع
// لـ`context.getApplicationInfo().icon` (الأيقونة التكيفية) من غير أي تحذير.
// فالعيب بييجي من السكوت مش من الكتابة — وعشان كده البوابة دي بتقرا الكود.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/audio_handler.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';

/// بيرجّع نص الأقواس من `(` الأولى لحد القوس اللي بيقفلها.
String _callArguments(String source, int openParen) {
  var depth = 0;
  for (var i = openParen; i < source.length; i++) {
    final c = source[i];
    if (c == '(') depth++;
    if (c == ')') {
      depth--;
      if (depth == 0) return source.substring(openParen, i + 1);
    }
  }
  return source.substring(openParen);
}

void main() {
  test('إشعار المشغّل بيستخدم أيقونة إشعار حقيقية', () {
    expect(kAudioServiceConfig.androidNotificationIcon,
        'drawable/$kNotificationIconName',
        reason: 'أيقونة المشغّل لازم تكون نفس الاسم المشترك');
    expect(kNotificationIconName, isNot(contains('launcher')),
        reason: 'أيقونة الـlauncher طبقة adaptive مش أيقونة إشعار');
  });

  test('الأيقونة محفوظة في keep.xml عشان الشايكر ما يشيلهاش', () {
    final keep = File('android/app/src/main/res/raw/keep.xml');
    expect(keep.existsSync(), isTrue);
    expect(keep.readAsStringSync(), contains('@drawable/$kNotificationIconName'),
        reason: 'من غير keep.xml الشايكر بيشيلها من الـrelease '
            'وبيرجع id = 0 وقت التشغيل');
  });

  test('كل AndroidNotificationDetails في lib/ بيمرّر icon صريح', () {
    final offenders = <String>[];
    var found = 0;
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final source = entity.readAsStringSync();
      const needle = 'AndroidNotificationDetails(';
      var index = source.indexOf(needle);
      while (index >= 0) {
        found++;
        final args = _callArguments(source, index + needle.length - 1);
        if (!RegExp(r'\bicon:\s*kNotificationIconName').hasMatch(args)) {
          final line = '\n'.allMatches(source.substring(0, index)).length + 1;
          offenders.add('${entity.path}:$line');
        }
        index = source.indexOf(needle, index + needle.length);
      }
    }
    expect(found, greaterThanOrEqualTo(3),
        reason: 'عدد الإشعارات اللي اتفحصت أقل من المتوقع — البوابة مش بتقرا '
            'الملفات الصح، وده أسوأ من الفشل');
    expect(offenders, isEmpty,
        reason: 'إشعارات من غير أيقونة صريحة: بترجع لأيقونة التطبيق التكيفية '
            'وبتطلع شريحة مسطحة في شريط الحالة');
  });

  test('مفيش setSmallIcon في Kotlin بأيقونة غير أيقونة الإشعار', () {
    final offenders = <String>[];
    for (final entity in Directory('android/app/src/main/kotlin')
        .listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.kt')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (!line.contains('setSmallIcon(')) continue;
        if (!line.contains('R.drawable.$kNotificationIconName')) {
          offenders.add('${entity.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'setSmallIcon بأيقونة مش أيقونة إشعار: '
            '$offenders');
  });
}
