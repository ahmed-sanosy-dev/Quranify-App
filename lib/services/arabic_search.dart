/// تطبيع عربي مشترك للبحث: يشيل التشكيل والتطويل ويوحّد الألف والياء
/// والتاء المربوطة.
///
/// مستخدم في بحث الأحاديث وبحث الأذكار (وبعده أسماء الله). التطبيع للبحث فقط،
/// والنص المعروض ما بيتغيّرش أبدًا.
///
/// عيب R4-٤ (١١ ديسمبر ٢٠٢٦): بحث الأذكار كان بيعمل `contains` على النص
/// الخام، فكلمة «اللهم» بلا تشكيل ما كانتش بتلاقي «اللَّهُمَّ».
String normalizeArabicForSearch(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    // التشكيل: الفتحة والضمة والكسرة والسكون والشدة والتنوين والألف الخنجرية
    // وعلامات الوقف والمدّ.
    if ((rune >= 0x064B && rune <= 0x065F) ||
        rune == 0x0670 ||
        (rune >= 0x06D6 && rune <= 0x06ED) ||
        rune == 0x0640 ||
        rune == 0x0610 ||
        (rune >= 0x0612 && rune <= 0x061A)) {
      continue;
    }
    switch (rune) {
      case 0x0623: // أ
      case 0x0625: // إ
      case 0x0622: // آ
      case 0x0671: // ٱ
        buffer.writeCharCode(0x0627);
        break;
      case 0x0649: // ى
      case 0x0626: // ئ
        buffer.writeCharCode(0x064A);
        break;
      case 0x0624: // ؤ
        buffer.writeCharCode(0x0648);
        break;
      case 0x0629: // ة
        buffer.writeCharCode(0x0647);
        break;
      default:
        buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// هل النص [haystack] فيه البحث [needle] بعد التطبيع؟
///
/// الأرقام العربية الهندية بتتحوّل للاتينية قبل المقارنة، فالبحث بـ«١٨» أو
/// «18» بيلاقي نفس النتيجة.
bool arabicContains(String haystack, String needle) {
  final normalizedNeedle = normalizeArabicForSearch(_unifyDigits(needle));
  if (normalizedNeedle.trim().isEmpty) return true;
  final normalizedHaystack = normalizeArabicForSearch(_unifyDigits(haystack));
  if (normalizedHaystack.contains(normalizedNeedle)) return true;
  // «الروف» بلا همزة مقابل «الرؤوف»: بعد توحيد الهمزة بتبقى «الرووف» بحرف
  // واو مضعّف، فبنقارن كمان بالصيغة اللي الحروف المضعّفة فيها حرف واحد.
  final looseNeedle = _collapseDoubles(normalizedNeedle);
  // بحث قصير جدًا بعد التضعيف (زي «زززز» ← «ز») بيدّي نتايج عشوائية.
  if (looseNeedle.length < 3) return false;
  return _collapseDoubles(normalizedHaystack).contains(looseNeedle);
}

/// بتحوّل الحروف المضعّفة لحرف واحد («الرووف» ← «الروف»).
String _collapseDoubles(String input) {
  final buffer = StringBuffer();
  int? previous;
  for (final rune in input.runes) {
    if (rune != previous) buffer.writeCharCode(rune);
    previous = rune;
  }
  return buffer.toString();
}

String _unifyDigits(String input) {
  const String eastern = '٠١٢٣٤٥٦٧٨٩';
  const String western = '0123456789';
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    final index = eastern.indexOf(String.fromCharCode(rune));
    buffer.write(index < 0 ? String.fromCharCode(rune) : western[index]);
  }
  return buffer.toString();
}
