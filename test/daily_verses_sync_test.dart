// الجدول في الـnative لازم يفضل مطابق للجدول في Dart.
//
// الودجت بيحسب آية اليوم بنفسه في Kotlin (`DailyVerseNative`) عشان يشتغل من غير
// Dart. يعني فيه جدولين. الملف في الكوتلن **مولَّد** من المصدر في Dart
// (`tool/sync_daily_verses.dart`)، والاختبار ده بيفشل أول ما الاتنين يفترقوا.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran/quran.dart' as quran;
import 'package:quran_fi/services/daily_verses.dart';

import '../tool/sync_daily_verses.dart' as sync;

const String _kotlinPath =
    'android/app/src/main/kotlin/com/tarteel/app/DailyVerseNative.kt';

void main() {
  String kotlin() {
    final file = File(_kotlinPath);
    expect(file.existsSync(), isTrue, reason: 'الملف المولَّد مش موجود');
    return file.readAsStringSync();
  }

  test('ملف الكوتلن مطابق للمصدر — شغّل dart run tool/sync_daily_verses.dart',
      () {
    expect(kotlin(), sync.renderKotlin(),
        reason: 'الجدول في الـnative اختلف عن الجدول في Dart');
  });

  test('الجدول ٥٥ آية، وكل آية في الكوتلن بنفس نص حزمة quran', () {
    final source = kotlin();
    expect(DailyVerses.table.length, 55);
    for (final verse in DailyVerses.table) {
      expect(source, contains('Verse(${verse.surah}, ${verse.ayah}, '),
          reason: '${verse.surah}:${verse.ayah} مش في الكوتلن');
      final text = quran
          .getVerse(verse.surah, verse.ayah)
          .replaceAll(r'\', r'\\')
          .replaceAll('"', r'\"')
          .replaceAll(r'$', r'\$');
      expect(source, contains(text),
          reason: 'نص ${verse.surah}:${verse.ayah} مختلف بين اللغتين');
    }
  });

  test('اختيار اليوم في الكوتلن بنفس صيغة Dart', () {
    final source = kotlin();
    expect(source, contains('(dayOfYear(date) - 1) % table.size'),
        reason: 'لو الصيغة اتغيّرت في لغتين، نفس اليوم هيطلع آيتين');
  });

  test('المصدر في Dart بيشاور على الملف المولَّد والعكس', () {
    final dart = File('lib/services/daily_verses.dart').readAsStringSync();
    expect(dart, contains('DailyVerseNative.kt'));
    expect(kotlin(), contains('lib/services/daily_verses.dart'));
  });
}
