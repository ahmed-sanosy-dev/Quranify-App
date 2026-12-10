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
  "birds": Icons.flutter_dash,
  // الإضافية CC0/Public Domain (موثّقة في docs/asset-register.md)
  "rain_cc0": Icons.water_drop_outlined,
  "beach_cc0": Icons.tsunami,
  "fire_cc0": Icons.whatshot_outlined,
  "birds_cc0": Icons.park_outlined,
};

/// أسماء الأصوات بالعربي — تظهر تحت كل أيقونة في قائمة الاختيار.
const Map<String, String> soundLabels = {
  "empty": "بدون صوت",
  "rain": "مطر",
  "rain_cc0": "مطر خفيف",
  "beach": "موج",
  "beach_cc0": "شاطئ هادئ",
  "fire": "نار",
  "fire_cc0": "نار حطب",
  "birds": "عصافير",
  "birds_cc0": "طيور الحديقة",
};

/// ترتيب العرض في الشبكة (٣×٣): بدون صوت أولًا ثم الأصوات.
const List<String> soundOrder = <String>[
  "empty",
  "rain",
  "rain_cc0",
  "beach",
  "beach_cc0",
  "fire",
  "fire_cc0",
  "birds",
  "birds_cc0",
];
