// Map with all sounds and their IconData
//
// FR-14 (معدَّل ١٠ ديسمبر ٢٠٢٦): قرار أحمد — الأربعة الأصلية ترجع زي ما كانت
// بالظبط (مطر، مواج، نار، طيور)، والأربعة الجديدة CC0 تتضاف كأصوات إضافية،
// فالمستخدم يختار من ٨ أصوات. «empty» ليس صوتًا: هو حالة الإيقاف ويأخذ صفر.
import 'package:flutter/material.dart';

final Map<String, IconData> sounds = {
  "empty": Icons.cloud_off,
  // الأصلية (موروثة من نسخة أحمد القديمة، ترخيصها غير موثّق — انظر
  // docs/asset-register.md)
  "rain": Icons.cloudy_snowing,
  "beach": Icons.waves,
  "fire": Icons.local_fire_department,
  "birds": Icons.emoji_nature,
  // الإضافية CC0/Public Domain (موثّقة في docs/asset-register.md)
  "rain_cc0": Icons.water_drop_outlined,
  "beach_cc0": Icons.tsunami,
  "fire_cc0": Icons.whatshot_outlined,
  "birds_cc0": Icons.park_outlined,
};

/// أسماء الأصوات بالعربي — تُستخدم في التلميحات وفي قائمة الاختيار.
const Map<String, String> soundLabels = {
  "empty": "بدون صوت",
  "rain": "مطر",
  "beach": "مواج",
  "fire": "نار",
  "birds": "طيور",
  "rain_cc0": "مطر هادئ",
  "beach_cc0": "موج الشاطئ",
  "fire_cc0": "نار الحطب",
  "birds_cc0": "عصافير الحديقة",
};
