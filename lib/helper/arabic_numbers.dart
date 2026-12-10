// أرقام عربية هندية (٠-٩) وقاعدة جمع «آية» لواجهة المصحف.
//
// سبب الملف (١٠ ديسمبر ٢٠٢٦): واجهة المصحف كانت تعرض أرقامًا لاتينية، والجمع
// كان «7 آية» بدل «٧ آيات».

const List<String> _arabicIndic = <String>[
  '٠',
  '١',
  '٢',
  '٣',
  '٤',
  '٥',
  '٦',
  '٧',
  '٨',
  '٩',
];

/// يحوّل كل رقم لاتيني في النص إلى نظيره العربي الهندي، ويترك ما عداه.
String arabicDigits(Object value) {
  final text = value.toString();
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      buffer.write(_arabicIndic[rune - 0x30]);
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// صيغة العدد مع كلمة «آية»: ١ آية، ٢ آيتان، ٣–١٠ آيات، ١١ وأكثر آية.
String ayahCountLabel(int count) {
  final word = switch (count) {
    1 => 'آية',
    2 => 'آيتان',
    >= 3 && <= 10 => 'آيات',
    _ => 'آية',
  };
  return '${arabicDigits(count)} $word';
}

/// صيغة العدد مع كلمة «ذكر»: ١ ذكر، ٢ ذكران، ٣–١٠ أذكار، ١١ وأكثر ذكرًا.
String zikrCountLabel(int count) {
  final word = switch (count) {
    1 => 'ذكر',
    2 => 'ذكران',
    >= 3 && <= 10 => 'أذكار',
    _ => 'ذكرًا',
  };
  return '${arabicDigits(count)} $word';
}
