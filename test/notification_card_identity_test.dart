import 'dart:io';

import 'package:flutter/material.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/audio_handler.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// ١٧ ديسمبر ٢٠٢٦: كارت الإشعار في الدرج كان بيطلع بلون النظام الديناميكي
/// (برتقالي/خوخي) مش بلون ترتيل، وصورة الغلاف كانت صورة من Unsplash
/// مربوط بالرابط — فالنص الأبيض كان بيغرق فوق أفتح جزء منها.
///
/// الاتنين مش تفاصيل ذوق: الإشعار ده أول حاجة المستخدم بيشوفها وهو بره
/// التطبيق، ولازم يبان من التطبيق. والصورة أصل من برّه التطبيق، وده ممنوع.
void main() {
  group('هوية كارت الإشعار', () {
    test('لون الإشعار مثبّت على لون ترتيل، مش لون النظام الديناميكي', () {
      expect(
        kAudioServiceConfig.notificationColor,
        const Color(0xFF0B6B52),
        reason: 'القيمة اللي اتقررت: أكسنت «ورق»',
      );
      expect(
        kAudioServiceConfig.notificationColor,
        isNotNull,
        reason: 'من غير notificationColor أندرويد بيختار لون ديناميكي، '
            'فالكارت بيطلع برتقالي مش أخضر ترتيل',
      );
      expect(
        kAudioServiceConfig.notificationColor,
        TarteelTokens.notificationAccent,
        reason: 'لون واحد ثابت للهوية، مش لون النظام الديناميكي',
      );
    });

    test('مفيش صورة غلاف من شبكة خارجية في الإشعار', () {
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (!line.contains('artUri')) continue;
          if (line.contains('http://') || line.contains('https://')) {
            offenders.add('${entity.path}:${i + 1}');
          }
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: 'صورة الغلاف في الإشعار لازم تكون أصل من أصول التطبيق أو '
            'مفيش صورة خالص. أصل مربوط من موقع تالت ممنوع، '
            'وبيخلي النص الأبيض يغرق فوق صورة فاتحة',
      );
    });
  });
}
