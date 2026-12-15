// يولّد جدول آية اليوم في الـnative من **نفس مصدر نص صفحة القراءة**.
//
// ليه: الودجت لازم يقدر يحسب آية اليوم ويكتب الـprefs من غير Dart، ولازم النص
// اللي بيعرضه يبقى حرف بحرف نفس نص صفحة المصحف. صفحة القراءة بتعرض
// `QuranRepository` (assets/quran/quran-uthmani.txt، نص تنزيل)، مش نص حزمة
// `quran`. فالمولّد بيقرا نفس ملف الأصل بنفس قاعدة البسملة بتاعة
// `QuranRepository`، و`test/daily_verses_sync_test.dart` بيقارن كل آية حرف
// بحرف مع اللي الصفحة بتقراه ويفشل عند أي اختلاف.
//
// التشغيل: dart run tool/sync_daily_verses.dart
import 'dart:convert';
import 'dart:io';

import 'package:quran_fi/services/daily_verses.dart';

const String _outPath =
    'android/app/src/main/kotlin/com/tarteel/app/DailyVerseNative.kt';
const String _uthmaniPath = 'assets/quran/quran-uthmani.txt';
const String _simplePath = 'assets/quran/quran-simple-clean.txt';
const String _metadataPath = 'assets/quran/surah-metadata.json';

/// نفس كلمات البسملة في `QuranRepository.basmalaWords`.
const List<String> _basmalaWords = <String>['بسم', 'الله', 'الرحمن', 'الرحيم'];

/// نفس السور التي لا تُفتتح ببسملة قبل أول آية في `QuranRepository`.
const Set<int> _surahsWithoutBasmala = <int>{1, 9};

Map<(int, int), String> _readVerses(String path) {
  final result = <(int, int), String>{};
  for (final line in File(path).readAsLinesSync()) {
    if (line.trim().isEmpty) continue;
    final parts = line.split('|');
    if (parts.length < 3) continue;
    result[(int.parse(parts[0]), int.parse(parts[1]))] =
        parts.sublist(2).join('|');
  }
  return result;
}

/// نص الآية كما تعرضه صفحة القراءة (البسملة مفصولة عن أول آية).
String _pageText(
  Map<(int, int), String> uthmani,
  Map<(int, int), String> simple,
  int surah,
  int ayah,
) {
  final raw = uthmani[(surah, ayah)];
  if (raw == null) throw StateError('مفيش نص لـ$surah:$ayah في الأصل');
  final opening = ayah == 1 && !_surahsWithoutBasmala.contains(surah);
  if (!opening) return raw;
  final simpleWords = (simple[(surah, ayah)] ?? '').split(' ');
  for (var i = 0; i < _basmalaWords.length; i++) {
    if (i >= simpleWords.length || simpleWords[i] != _basmalaWords[i]) {
      throw StateError('السورة $surah ما بتبدأش بالبسملة في الأصل');
    }
  }
  final words = raw.split(' ');
  return words.skip(_basmalaWords.length).join(' ');
}

String _surahName(int index) {
  final metadata = jsonDecode(File(_metadataPath).readAsStringSync())
      as Map<String, dynamic>;
  for (final entry in metadata['surahs'] as List<dynamic>) {
    final map = entry as Map<String, dynamic>;
    if (map['index'] == index) return map['name'] as String;
  }
  throw StateError('مفيش اسم للسورة $index');
}

String _escape(String value) => value
    .replaceAll('\\', '\\\\')
    .replaceAll('"', '\\"')
    .replaceAll(r'$', r'\$');

/// بصمة نص الجدول: FNV-1a ٣٢ بت. بتتحسب من النصوص نفسها (مش رقم يدوي)، فأي
/// تغيير في حرف واحد بيغيّرها والودجت بيكتب المحفوظ من جديد.
String textVersionOf(List<String> texts) {
  var hash = 0x811c9dc5;
  for (final text in texts) {
    for (final unit in utf8.encode(text)) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    hash ^= 0x0a;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

String renderKotlin() {
  final uthmani = _readVerses(_uthmaniPath);
  final simple = _readVerses(_simplePath);
  final rows = <({int surah, int ayah, String name, String text})>[];
  for (final verse in DailyVerses.table) {
    rows.add((
      surah: verse.surah,
      ayah: verse.ayah,
      name: _surahName(verse.surah),
      text: _pageText(uthmani, simple, verse.surah, verse.ayah),
    ));
  }
  final version = textVersionOf([for (final row in rows) row.text]);

  final b = StringBuffer();
  b.writeln('package com.tarteel.app');
  b.writeln();
  b.writeln('import java.util.Calendar');
  b.writeln();
  b.writeln('// ملف مولَّد — متعدّلش فيه بإيدك.');
  b.writeln('//');
  b.writeln(
      '// الجدول (سورة:آية) من lib/services/daily_verses.dart، والنص من نفس');
  b.writeln(
      '// أصل صفحة القراءة: assets/quran/quran-uthmani.txt (نص تنزيل) بنفس');
  b.writeln('// قاعدة البسملة في QuranRepository.');
  b.writeln('// أداة التوليد: tool/sync_daily_verses.dart');
  b.writeln(
      '// الاختبار: test/daily_verses_sync_test.dart (بيقارن كل آية حرف بحرف).');
  b.writeln('object DailyVerseNative {');
  b.writeln(
      '    data class Verse(val surah: Int, val ayah: Int, val surahName: String, val text: String)');
  b.writeln();
  b.writeln(
      '    /** بصمة نص الجدول: لو المحفوظ في الـprefs غيرها، بيتكتب من جديد. */');
  b.writeln('    const val TEXT_VERSION = "$version"');
  b.writeln();
  b.writeln('    val table: List<Verse> = listOf(');
  for (final row in rows) {
    b.writeln(
        '        Verse(${row.surah}, ${row.ayah}, "${_escape(row.name)}", '
        '"${_escape(row.text)}"),');
  }
  b.writeln('    )');
  b.writeln();
  b.writeln(
      '    /** رقم اليوم في السنة (١..٣٦٦) — نفس صيغة DailyVerses.dayOfYear. */');
  b.writeln(
      '    fun dayOfYear(date: Calendar): Int = date.get(Calendar.DAY_OF_YEAR)');
  b.writeln();
  b.writeln(
      '    /** نفس اختيار Dart: (رقم اليوم - ١) باقي القسمة على عدد الآيات. */');
  b.writeln('    fun pickForDate(date: Calendar): Verse {');
  b.writeln('        val index = (dayOfYear(date) - 1) % table.size');
  b.writeln('        return table[index]');
  b.writeln('    }');
  b.writeln();
  b.writeln('    /**');
  b.writeln(
      '     * مفتاح اليوم `yyyy-mm-dd` بنفس صيغة WidgetPrayerData.dayKey في Dart.');
  b.writeln(
      '     * ودجت المواقيت بيقارنه بتاريخ الجهاز ويعرف إن البيانات قديمة.');
  b.writeln('     */');
  b.writeln('    fun dayKey(calendar: Calendar): String {');
  b.writeln(
      '        val year = calendar.get(Calendar.YEAR).toString().padStart(4, \'0\')');
  b.writeln(
      '        val month = (calendar.get(Calendar.MONTH) + 1).toString().padStart(2, \'0\')');
  b.writeln(
      '        val day = calendar.get(Calendar.DAY_OF_MONTH).toString().padStart(2, \'0\')');
  b.writeln('        return year + "-" + month + "-" + day');
  b.writeln('    }');
  b.writeln();
  b.writeln('    /** أرقام عربية هندية — نفس arabicDigits في Dart. */');
  b.writeln('    fun arabicDigits(value: Int): String {');
  b.writeln('        val latin = value.toString()');
  b.writeln('        val out = StringBuilder(latin.length)');
  b.writeln('        for (c in latin) out.append(ARABIC_DIGITS[c - \'0\'])');
  b.writeln('        return out.toString()');
  b.writeln('    }');
  b.writeln();
  b.writeln(
      '    fun footerFor(verse: Verse): String = verse.surahName + " · آية " + arabicDigits(verse.ayah)');
  b.writeln();
  b.writeln('    data class Payload(');
  b.writeln('        val title: String,');
  b.writeln('        val body: String,');
  b.writeln('        val footer: String,');
  b.writeln('        val surah: Int,');
  b.writeln('        val ayah: Int,');
  b.writeln('    )');
  b.writeln();
  b.writeln('    /** نتيجة القرار: المحتوى، وهل لازم يتكتب في الـprefs. */');
  b.writeln(
      '    data class Choice(val payload: Payload, val needsWrite: Boolean)');
  b.writeln();
  b.writeln('    /**');
  b.writeln(
      '     * يقرر محتوى الودجت: المحفوظ لو موجود وبنفس بصمة النص، وإلا آية اليوم');
  b.writeln(
      '     * المحسوبة هنا (ولازم تتكتب). الدالة pure عشان تتختبر من غير أندرويد.');
  b.writeln('     */');
  b.writeln('    fun choose(');
  b.writeln('        savedTitle: String?,');
  b.writeln('        savedBody: String?,');
  b.writeln('        savedFooter: String?,');
  b.writeln('        savedSurah: Int,');
  b.writeln('        savedAyah: Int,');
  b.writeln('        savedTextVersion: String?,');
  b.writeln('        date: Calendar,');
  b.writeln('        defaultTitle: String,');
  b.writeln('        defaultBody: String,');
  b.writeln('        defaultFooter: String,');
  b.writeln('        defaultSurah: Int,');
  b.writeln('        defaultAyah: Int,');
  b.writeln('    ): Choice {');
  b.writeln('        val daily = pickForDate(date)');
  b.writeln('        val stale = savedTextVersion != TEXT_VERSION');
  b.writeln('        if (savedBody.isNullOrBlank() || stale) {');
  b.writeln('            if (table.isEmpty()) {');
  b.writeln('                return Choice(');
  b.writeln(
      '                    Payload(defaultTitle, defaultBody, defaultFooter, defaultSurah, defaultAyah),');
  b.writeln('                    needsWrite = false,');
  b.writeln('                )');
  b.writeln('            }');
  b.writeln('            return Choice(');
  b.writeln('                Payload(');
  b.writeln('                    "آية اليوم",');
  b.writeln('                    daily.text,');
  b.writeln('                    footerFor(daily),');
  b.writeln('                    daily.surah,');
  b.writeln('                    daily.ayah,');
  b.writeln('                ),');
  b.writeln('                needsWrite = true,');
  b.writeln('            )');
  b.writeln('        }');
  b.writeln(
      '        val surah = if (savedSurah > 0) savedSurah else daily.surah');
  b.writeln('        val ayah = if (savedAyah > 0) savedAyah else daily.ayah');
  b.writeln('        return Choice(');
  b.writeln('            Payload(');
  b.writeln(
      '                savedTitle?.takeIf { it.isNotBlank() } ?: "آية اليوم",');
  b.writeln('                savedBody,');
  b.writeln(
      '                savedFooter?.takeIf { it.isNotBlank() } ?: footerFor(daily),');
  b.writeln('                surah,');
  b.writeln('                ayah,');
  b.writeln('            ),');
  b.writeln('            needsWrite = false,');
  b.writeln('        )');
  b.writeln('    }');
  b.writeln();
  b.writeln('    private val ARABIC_DIGITS =');
  b.writeln(
      '        charArrayOf(\'٠\', \'١\', \'٢\', \'٣\', \'٤\', \'٥\', \'٦\', \'٧\', \'٨\', \'٩\')');
  b.writeln('}');
  return b.toString();
}

void main() {
  final content = renderKotlin();
  File(_outPath).writeAsStringSync(content);
  stdout.writeln('wrote $_outPath (${content.length} bytes, '
      '${DailyVerses.table.length} verses)');
}
