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
    // علامات لاتينية فوق الحروف، والهمزات المطبوعة (ʾ ʿ ʼ ’)، بتتشال عشان
    // البحث اللاتيني في الأذكار يلاقي: «asbahna» مقابل «Aṣbaḥnā».
    if ((rune >= 0x0300 && rune <= 0x036F) ||
        rune == 0x02BE ||
        rune == 0x02BF ||
        rune == 0x02BC ||
        rune == 0x2018 ||
        rune == 0x2019) {
      continue;
    }
    // الحروف اللاتينية المزوّدة بنقطة أو ماكرون (نقل الأذكار) بترجع لأصلها.
    final foldedLatin = _foldLatin(rune);
    if (foldedLatin != null) {
      buffer.write(foldedLatin);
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
  // حروف لاتينية كبيرة وصغيرة بتتساوى في البحث.
  return buffer.toString().toLowerCase();
}

/// بيرجّع الحرف اللاتيني الأصلي للرموز المزوّدة، أو null لو الرمز مش منهم.
String? _foldLatin(int rune) {
  return switch (rune) {
    0x1E63 || 0x1E62 => 's', // ṣ Ṣ
    0x1E25 || 0x1E24 => 'h', // ḥ Ḥ
    0x1E6D || 0x1E6C => 't', // ṭ Ṭ
    0x1E93 || 0x1E92 => 'z', // ẓ Ẓ
    0x1E0D || 0x1E0C => 'd', // ḍ Ḍ
    0x1E6F || 0x1E6E => 't', // ṯ Ṯ
    0x1E0F || 0x1E0E => 'd', // ḏ Ḏ
    0x1E2B || 0x1E2A => 'h', // ḫ Ḫ
    0x0121 || 0x0120 => 'g', // ġ Ġ
    0x0161 || 0x0160 => 's', // š Š
    0x0101 || 0x0100 => 'a', // ā Ā
    0x0113 || 0x0112 => 'e', // ē Ē
    0x012B || 0x012A => 'i', // ī Ī
    0x016B || 0x016A => 'u', // ū Ū
    0x1E96 => 'h', // ẖ
    0x1E97 => 't', // ẗ
    _ => null,
  };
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
