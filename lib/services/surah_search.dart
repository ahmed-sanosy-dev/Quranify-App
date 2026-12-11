import 'package:quran_fi/models/surah.dart';

/// FR-35: بحث عربي/إنجليزي برقم السورة، بدون تشكيل ولا مسافات.
String normalizeSurahQuery(String input) {
  var text = input.trim().toLowerCase();
  // التشكيل العربي والتطويل
  text = text.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
  // توحيد الألف والياء والتاء المربوطة
  text = text.replaceAll(RegExp(r'[\u0622\u0623\u0625\u0671]'), '\u0627');
  text = text.replaceAll('\u0649', '\u064A');
  text = text.replaceAll('\u0629', '\u0647');
  // المسافات والشرطات
  text = text.replaceAll(RegExp(r'[\s\-_\u060C,.]'), '');
  // R1 (١٢ ديسمبر ٢٠٢٦): الأرقام العربية-الهندية (٠-٩) والفارسية (۰-۹)
  // بترجع لاتينية قبل المقارنة، فالبحث بـ«١٨» بيلاقي السورة ١٨ زي «18».
  // قبل كده الشرط `^[0-9]+$` كان بيفشل على أي رقم عربي.
  text = text.replaceAllMapped(
    RegExp(r'[\u0660-\u0669\u06F0-\u06F9]'),
    (match) {
      final code = match.group(0)!.codeUnitAt(0);
      final digit = code >= 0x06F0 ? code - 0x06F0 : code - 0x0660;
      return '$digit';
    },
  );
  return text;
}

/// يرجع true لو السورة تطابق نص البحث (عربي أو إنجليزي أو رقم السورة).
bool surahMatchesQuery(Surah surah, String rawQuery) {
  final query = normalizeSurahQuery(rawQuery);
  if (query.isEmpty) return true;

  if (RegExp(r'^[0-9]+$').hasMatch(query) &&
      surah.id.toString() == int.parse(query).toString()) {
    return true;
  }

  return normalizeSurahQuery(surah.arabicTitle).contains(query) ||
      normalizeSurahQuery(surah.title).contains(query);
}
