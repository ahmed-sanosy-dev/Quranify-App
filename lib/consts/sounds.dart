// Map with all sounds and their IconData
//
// FR-14: المطر والمواج فقط هما الصوتان الظاهران في الواجهة.
// «empty» ليس صوتًا: هو حالة الإيقاف ويأخذ الفهرس صفر.
import 'package:flutter/material.dart';

final Map<String, IconData> sounds = {
  "empty": Icons.cloud_off,
  "rain": Icons.cloudy_snowing,
  "beach": Icons.waves,
};
