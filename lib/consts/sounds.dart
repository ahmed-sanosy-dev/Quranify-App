// Map with all sounds and their IconData
//
// FR-14 (معدَّل ١٠ ديسمبر ٢٠٢٦): أربعة أصوات ظاهرة في المشغّل — مطر، مواج،
// نار، طيور — بقرار أحمد بعد ما سأل ليه اتشالوا. thunder.mp3 موجود في
// assets وغير مستعمل. «empty» ليس صوتًا: هو حالة الإيقاف ويأخذ الفهرس صفر.
import 'package:flutter/material.dart';

final Map<String, IconData> sounds = {
  "empty": Icons.cloud_off,
  "rain": Icons.cloudy_snowing,
  "beach": Icons.waves,
  "fire": Icons.local_fire_department,
  "birds": Icons.emoji_nature,
};
