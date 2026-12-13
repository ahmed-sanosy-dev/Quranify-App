// الجدول في الـnative لازم يفضل مطابق لجدول Dart **ولنص صفحة القراءة**.
//
// عيب (١٣ ديسمبر ٢٠٢٦، قياس المحاكي): نص الودجت كان جاي من حزمة `quran`، وصفحة
// القراءة بتقرا من `assets/quran/quran-uthmani.txt`، فطلعوا مختلفين في علامتين
// تشكيل (`reading_page_has_body_exact=NO`). الملف في الكوتلن بقى **مولَّد** من
// نفس أصل الصفحة (`tool/sync_daily_verses.dart`)، والاختبار ده بيفشل عند أي
// اختلاف حرف واحد.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/daily_verses.dart';
import 'package:quran_fi/services/quran_repository.dart';

import '../tool/sync_daily_verses.dart' as sync;

const String _kotlinPath =
    'android/app/src/main/kotlin/com/tarteel/app/DailyVerseNative.kt';

String _escape(String value) => value
    .replaceAll(r'\', r'\\')
    .replaceAll('"', r'\"')
    .replaceAll(r'$', r'\$');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
  });

  String kotlin() {
    final file = File(_kotlinPath);
    expect(file.existsSync(), isTrue, reason: 'الملف المولَّد مش موجود');
    return file.readAsStringSync();
  }

  test('نص كل آية في الودجت هو نفسه نص صفحة القراءة حرف بحرف', () {
    final source = kotlin();
    for (final verse in DailyVerses.table) {
      final page = mushaf.verse(verse.surah, verse.ayah);
      expect(page, isNotNull, reason: '${verse.surah}:${verse.ayah} مش في الأصل');
      expect(source, contains(_escape(page!.uthmani)),
          reason: 'نص ${verse.surah}:${verse.ayah} في الودجت مختلف عن الصفحة');
    }
  });

  test('العلامات اللي كانت مختلفة (16:128) بقت من الأصل', () {
    final page = mushaf.verse(16, 128)!.uthmani;
    expect(page.contains('\u06df'), isTrue,
        reason: 'نص الأصل فيه U+06DF');
    expect(page.contains('\u06e1'), isFalse);
    expect(kotlin(), contains(_escape(page)),
        reason: 'الودجت لازم يعرض نفس رسم الأصل');
  });

  test('ملف الكوتلن مطابق للمصدر — شغّل dart run tool/sync_daily_verses.dart',
      () {
    expect(kotlin(), sync.renderKotlin(),
        reason: 'الجدول في الـnative اختلف عن الجدول في Dart');
  });

  test('الجدول ٥٥ آية والسورة/الآية في الكوتلن مطابقة لجدول Dart', () {
    final source = kotlin();
    expect(DailyVerses.table.length, 55);
    for (final verse in DailyVerses.table) {
      expect(source, contains('Verse(${verse.surah}, ${verse.ayah}, '),
          reason: '${verse.surah}:${verse.ayah} مش في الكوتلن');
    }
  });

  test('اختيار اليوم في الكوتلن بنفس صيغة Dart', () {
    expect(kotlin(), contains('(dayOfYear(date) - 1) % table.size'),
        reason: 'لو الصيغة اتغيّرت في لغتين، نفس اليوم هيطلع آيتين');
  });

  test('بصمة النص مولَّدة من النصوص، فبتتغيّر لو أي حرف اتغيّر', () {
    final source = kotlin();
    final match = RegExp(r'const val TEXT_VERSION = "([0-9a-f]{8})"')
        .firstMatch(source);
    expect(match, isNotNull, reason: 'من غير البصمة الودجت ما بيعرفش المحفوظ قديم');
    expect(source, contains('savedTextVersion != TEXT_VERSION'));
  });

  test('البصمة رقم محسوب مش رقم يدوي: تغيير حرف واحد بيغيّرها', () {
    final texts = <String>[
      for (final verse in DailyVerses.table)
        mushaf.verse(verse.surah, verse.ayah)!.uthmani,
    ];
    final before = sync.textVersionOf(texts);
    final changed = List<String>.of(texts);
    changed[0] = '${changed[0]} ';
    expect(sync.textVersionOf(changed), isNot(before),
        reason: 'لو البصمة ما اتغيّرتش، المحفوظ القديم هيفضل عالق');
    expect(sync.textVersionOf(texts), before, reason: 'نفس النص = نفس البصمة');
  });

  test('المصدر في Dart بيشاور على الملف المولَّد والعكس', () {
    final dart = File('lib/services/daily_verses.dart').readAsStringSync();
    expect(dart, contains('DailyVerseNative.kt'));
    expect(kotlin(), contains('lib/services/daily_verses.dart'));
  });
}
