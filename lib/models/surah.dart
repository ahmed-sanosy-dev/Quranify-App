import 'package:audio_service/audio_service.dart';

class Surah {
  final int id; // index/number of surah
  final String title;
  final String arabicTitle;

  /// مكان النزول (makkah/madinah) وعدد الآيات — من `allSurahs`.
  /// R5: السطر التاني في القوائم/الشبكة كان لاتيني، والنص العربي اللي قارئ
  /// الشاشة بيقراه كان حاجة تانية. بقى سطر عربي واحد للاتنين.
  final String revelationPlace;
  final int versesCount;

  Surah({
    required this.id,
    required this.title,
    required this.arabicTitle,
    this.revelationPlace = '',
    this.versesCount = 0,
  });

  /// سطر عربي مفيد بدل الاسم اللاتيني: «مكية · ٧ آيات».
  String infoLine(String Function(String) toArabicDigits) {
    final place = switch (revelationPlace) {
      'makkah' => 'مكية',
      'madinah' => 'مدنية',
      _ => '',
    };
    if (versesCount <= 0) return place;
    final verses = toArabicDigits(versesCount.toString());
    final label = versesCount <= 10 ? 'آيات' : 'آية';
    return place.isEmpty ? '$verses $label' : '$place · $verses $label';
  }

  factory Surah.fromJson(Map<String, dynamic> json) {
    return switch (json) {
      {
        "id": int id,
        "name_simple": String title,
        "name_arabic": String arabicTitle,
      } =>
        Surah(
          id: id,
          title: title,
          arabicTitle: arabicTitle,
          revelationPlace: json["revelation_place"] as String? ?? '',
          versesCount: json["verses_count"] as int? ?? 0,
        ),
      _ => throw const FormatException(("Failed to load Surah.")),
    };
  }

  factory Surah.fromMediaItem(MediaItem mediaItem) {
    return Surah(
        id: int.parse(mediaItem.id),
        title: mediaItem.title,
        arabicTitle: mediaItem.extras?["arabicTitle"] ?? "");
  }
}
