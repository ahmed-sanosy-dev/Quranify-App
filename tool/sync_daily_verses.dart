// يولّد جدول آية اليوم في الـnative من نفس مصدر Dart.
//
// ليه: الودجت لازم يقدر يحسب آية اليوم ويكتب الـprefs من غير Dart (لو القناة
// وقعت أو التطبيق ما اتفتحش). بس جدولين بإيدين هيفترقوا، فالكوتلن بيتولّد من
// `lib/services/daily_verses.dart` + حزمة `quran`، و`test/daily_verses_sync_test.dart`
// بيفشل لو الملف المولَّد اختلف عن المصدر.
//
// التشغيل: dart run tool/sync_daily_verses.dart
import 'dart:io';

import 'package:quran/quran.dart' as quran;

import 'package:quran_fi/services/daily_verses.dart';

const String _outPath =
    'android/app/src/main/kotlin/com/tarteel/app/DailyVerseNative.kt';

String _escape(String value) => value
    .replaceAll('\\', '\\\\')
    .replaceAll('"', '\\"')
    .replaceAll(r'$', r'\$');

String renderKotlin() {
  final buffer = StringBuffer();
  buffer.writeln('package com.tarteel.app');
  buffer.writeln();
  buffer.writeln('import java.util.Calendar');
  buffer.writeln();
  buffer.writeln('// ملف مولَّد — متعدّلش فيه بإيدك.');
  buffer.writeln('//');
  buffer.writeln('// المصدر: lib/services/daily_verses.dart (الجدول) ونص الآيات من حزمة');
  buffer.writeln('// quran. أداة التوليد: tool/sync_daily_verses.dart');
  buffer.writeln('// الاختبار: test/daily_verses_sync_test.dart (بيفشل لو الملف اختلف).');
  buffer.writeln('object DailyVerseNative {');
  buffer.writeln(
      '    data class Verse(val surah: Int, val ayah: Int, val surahName: String, val text: String)');
  buffer.writeln();
  buffer.writeln('    val table: List<Verse> = listOf(');
  for (final verse in DailyVerses.table) {
    final text = _escape(quran.getVerse(verse.surah, verse.ayah));
    final name = _escape(quran.getSurahNameArabic(verse.surah));
    buffer.writeln(
        '        Verse(${verse.surah}, ${verse.ayah}, "$name", "$text"),');
  }
  buffer.writeln('    )');
  buffer.writeln();
  buffer.writeln('    /** رقم اليوم في السنة (١..٣٦٦) — نفس صيغة DailyVerses.dayOfYear. */');
  buffer.writeln(
      '    fun dayOfYear(date: Calendar): Int = date.get(Calendar.DAY_OF_YEAR)');
  buffer.writeln();
  buffer.writeln('    /** نفس اختيار Dart: (رقم اليوم - ١) باقي القسمة على عدد الآيات. */');
  buffer.writeln('    fun pickForDate(date: Calendar): Verse {');
  buffer.writeln('        val index = (dayOfYear(date) - 1) % table.size');
  buffer.writeln('        return table[index]');
  buffer.writeln('    }');
  buffer.writeln();
  buffer.writeln('    /** أرقام عربية هندية — نفس arabicDigits في Dart. */');
  buffer.writeln('    fun arabicDigits(value: Int): String {');
  buffer.writeln('        val latin = value.toString()');
  buffer.writeln('        val out = StringBuilder(latin.length)');
  buffer.writeln('        for (c in latin) out.append(ARABIC_DIGITS[c - \'0\'])');
  buffer.writeln('        return out.toString()');
  buffer.writeln('    }');
  buffer.writeln();
  buffer.writeln(
      '    fun footerFor(verse: Verse): String = verse.surahName + " · آية " + arabicDigits(verse.ayah)');
  buffer.writeln();
  buffer.writeln('    data class Payload(');
  buffer.writeln('        val title: String,');
  buffer.writeln('        val body: String,');
  buffer.writeln('        val footer: String,');
  buffer.writeln('        val surah: Int,');
  buffer.writeln('        val ayah: Int,');
  buffer.writeln('    )');
  buffer.writeln();
  buffer.writeln('    /** نتيجة القرار: المحتوى، وهل لازم يتكتب في الـprefs. */');
  buffer.writeln('    data class Choice(val payload: Payload, val needsWrite: Boolean)');
  buffer.writeln();
  buffer.writeln('    /**');
  buffer.writeln('     * يقرر محتوى الودجت: المحفوظ لو موجود، وإلا آية اليوم المحسوبة هنا');
  buffer.writeln('     * (ولازم تتكتب). الدوال دي pure عشان تتختبر من غير أندرويد.');
  buffer.writeln('     */');
  buffer.writeln('    fun choose(');
  buffer.writeln('        savedTitle: String?,');
  buffer.writeln('        savedBody: String?,');
  buffer.writeln('        savedFooter: String?,');
  buffer.writeln('        savedSurah: Int,');
  buffer.writeln('        savedAyah: Int,');
  buffer.writeln('        date: Calendar,');
  buffer.writeln('        defaultTitle: String,');
  buffer.writeln('        defaultBody: String,');
  buffer.writeln('        defaultFooter: String,');
  buffer.writeln('        defaultSurah: Int,');
  buffer.writeln('        defaultAyah: Int,');
  buffer.writeln('    ): Choice {');
  buffer.writeln('        val daily = pickForDate(date)');
  buffer.writeln('        if (savedBody.isNullOrBlank()) {');
  buffer.writeln('            if (table.isEmpty()) {');
  buffer.writeln('                return Choice(');
  buffer.writeln('                    Payload(defaultTitle, defaultBody, defaultFooter, defaultSurah, defaultAyah),');
  buffer.writeln('                    needsWrite = false,');
  buffer.writeln('                )');
  buffer.writeln('            }');
  buffer.writeln('            return Choice(');
  buffer.writeln('                Payload(');
  buffer.writeln('                    "آية اليوم",');
  buffer.writeln('                    daily.text,');
  buffer.writeln('                    footerFor(daily),');
  buffer.writeln('                    daily.surah,');
  buffer.writeln('                    daily.ayah,');
  buffer.writeln('                ),');
  buffer.writeln('                needsWrite = true,');
  buffer.writeln('            )');
  buffer.writeln('        }');
  buffer.writeln('        val surah = if (savedSurah > 0) savedSurah else daily.surah');
  buffer.writeln('        val ayah = if (savedAyah > 0) savedAyah else daily.ayah');
  buffer.writeln('        return Choice(');
  buffer.writeln('            Payload(');
  buffer.writeln('                savedTitle?.takeIf { it.isNotBlank() } ?: "آية اليوم",');
  buffer.writeln('                savedBody,');
  buffer.writeln('                savedFooter?.takeIf { it.isNotBlank() } ?: footerFor(daily),');
  buffer.writeln('                surah,');
  buffer.writeln('                ayah,');
  buffer.writeln('            ),');
  buffer.writeln('            needsWrite = false,');
  buffer.writeln('        )');
  buffer.writeln('    }');
  buffer.writeln();
  buffer.writeln('    private val ARABIC_DIGITS =');
  buffer.writeln('        charArrayOf(\'٠\', \'١\', \'٢\', \'٣\', \'٤\', \'٥\', \'٦\', \'٧\', \'٨\', \'٩\')');
  buffer.writeln('}');
  return buffer.toString();
}

void main() {
  final content = renderKotlin();
  final file = File(_outPath);
  file.writeAsStringSync(content);
  stdout.writeln('wrote $_outPath (${content.length} bytes, '
      '${DailyVerses.table.length} verses)');
}
