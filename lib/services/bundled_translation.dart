/// ترجمة مضمّنة في التطبيق: النص كامل جوه الأصل، بلا شبكة وبلا سبينر.
///
/// **النص ما بيتعدّلش.** اللي جاي من الناشر بيتعرض زي ما هو: علامات الحواشي
/// `[12]` بتفضل جوه نص الآية، والحواشي نفسها في حقل مستقل. مفيش أي `replace`
/// ولا تنضيف هنا — أي تعديل في نص مرخّص بيخرج عن الترخيص.
///
/// **قاعدة العلامة:** العلامة أرقام بين قوسين مربعين وبس (`[12]`). أي قوس
/// تاني في النص توضيح من المترجم وجزء من النص (`[O Muḥammad]`،
/// `[i.e., the Qur’ān]`) — ٢٣٩٣ آية فيها أقواس مش علامات، وأي regex بياكل
/// `\[.*\]` هيمسحها. الفصل بالقاعدة دي، مش بأول قوس يتلاقى.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

/// بيانات الترجمة الوصفية — كلها من `meta.json` اللي السكربت بيولّده.
class TranslationMeta {
  const TranslationMeta({
    required this.key,
    required this.title,
    required this.publisher,
    required this.version,
    required this.direction,
    required this.language,
    required this.source,
    required this.surahs,
    required this.ayat,
  });

  final String key;
  final String title;
  final String publisher;
  final String version;
  final String direction;
  final String language;
  final String source;
  final int surahs;
  final int ayat;

  bool get isRtl => direction == 'rtl';

  factory TranslationMeta.fromJson(Map<String, dynamic> json) =>
      TranslationMeta(
        key: json['key'] as String,
        title: json['title'] as String,
        publisher: json['publisher'] as String,
        version: json['version'] as String,
        direction: json['direction'] as String,
        language: json['language'] as String? ?? 'en',
        source: json['source'] as String? ?? '',
        surahs: (json['surahs'] as num?)?.toInt() ?? 0,
        ayat: (json['ayat'] as num?)?.toInt() ?? 0,
      );
}

/// آية مترجمة: النص زي ما الناشر أصدره، والحواشي في حقلها.
class TranslatedVerse {
  const TranslatedVerse({required this.text, this.footnotes});

  final String text;
  final String? footnotes;

  /// أرقام علامات الحواشي داخل النص — أرقام بين قوسين وبس.
  List<int> get markerNumbers => RegExp(r'\[(\d+)\]')
      .allMatches(text)
      .map((match) => int.parse(match.group(1)!))
      .toList();

  /// هل العلامة رقم بين قوسين؟ (توضيحات المترجم لأ.)
  static bool isMarker(String bracketContent) =>
      RegExp(r'^\d+$').hasMatch(bracketContent);
}

class BundledTranslation {
  BundledTranslation({
    AssetBundle? bundle,
    this.key = 'english_saheeh',
  }) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final String key;

  TranslationMeta? _meta;
  Map<int, Map<int, TranslatedVerse>>? _verses;

  Future<TranslationMeta> meta() async {
    final cached = _meta;
    if (cached != null) return cached;
    final raw = await _bundle.loadString('assets/translations/$key/meta.json');
    final parsed =
        TranslationMeta.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    _meta = parsed;
    return parsed;
  }

  /// نص آية واحدة (null = مفيش ترجمة للآية).
  Future<TranslatedVerse?> verse(int surah, int ayah) async {
    final verses = await _load();
    return verses[surah]?[ayah];
  }

  Future<Map<int, Map<int, TranslatedVerse>>> _load() async {
    final cached = _verses;
    if (cached != null) return cached;
    final raw = await _bundle.loadString('assets/translations/$key/text.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final bySurah = <int, Map<int, TranslatedVerse>>{};
    for (final surah in decoded['surahs'] as List) {
      final map = surah as Map<String, dynamic>;
      final index = map['s'] as int;
      final ayat = <int, TranslatedVerse>{};
      for (final ayah in map['ayat'] as List) {
        final item = ayah as Map<String, dynamic>;
        ayat[item['a'] as int] = TranslatedVerse(
          text: item['t'] as String,
          footnotes: item['f'] as String?,
        );
      }
      bySurah[index] = ayat;
    }
    _verses = bySurah;
    return bySurah;
  }
}
