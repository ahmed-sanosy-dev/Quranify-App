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

  /// الحواشي مفصولة: رقم العلامة ← النص.
  Map<int, String> get notes => parseFootnotes(footnotes);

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

/// كل الترجمات المضمّنة في التطبيق، من الأصول نفسها.
///
/// القائمة بتتقرا من `AssetManifest` (كل `assets/translations/*/meta.json`)،
/// فمستحيل تعرض ترجمة مش موجودة، وإضافة ترجمة تانية = تحط مجلد وتضيفه في
/// `pubspec`، مش تعديل قائمة في الكود.
class BundledTranslations {
  const BundledTranslations({AssetBundle? bundle}) : _bundle = bundle;

  final AssetBundle? _bundle;

  Future<List<TranslationMeta>> available() async {
    final bundle = _bundle ?? rootBundle;
    final manifest = await AssetManifest.loadFromAssetBundle(bundle);
    final keys = manifest
        .listAssets()
        .where((key) =>
            key.startsWith('assets/translations/') &&
            key.endsWith('/meta.json'))
        .toList()
      ..sort();
    final metas = <TranslationMeta>[];
    for (final key in keys) {
      final raw = await bundle.loadString(key);
      metas.add(
          TranslationMeta.fromJson(jsonDecode(raw) as Map<String, dynamic>));
    }
    return metas;
  }
}

/// اسم اللغة بالعربي للعرض (البيانات فيها كود اللغة).
String translationLanguageAr(String code) => switch (code) {
      'en' => 'الإنجليزية',
      'ar' => 'العربية',
      'fr' => 'الفرنسية',
      'ur' => 'الأردية',
      _ => code,
    };

/// الحواشي من نص `f` لماب: رقم العلامة ← نص الحاشية.
///
/// **الفصل بالعلامة مش بالسطر.** حاشية واحدة ممكن تبقى أكتر من سطر، وسطر
/// جديد جوه حاشية مش معناه حاشية جديدة — أي فصل بـ`\n` بيدمج/يقطع غلط.
/// القاعدة نفسها اللي في النص: أرقام بين قوسين وبس.
Map<int, String> parseFootnotes(String? raw) {
  final notes = <int, String>{};
  if (raw == null || raw.isEmpty) return notes;
  final pattern = RegExp(r'\[(\d+)\]');
  final matches = pattern.allMatches(raw).toList();
  for (var i = 0; i < matches.length; i++) {
    final start = matches[i].end;
    final end = i + 1 < matches.length ? matches[i + 1].start : raw.length;
    notes[int.parse(matches[i].group(1)!)] =
        raw.substring(start, end).trim();
  }
  return notes;
}

/// قيمة صف الترجمة في الإعدادات: «اللغة · المترجم/الناشر».
///
/// النسخة مش هنا — مكانها شاشة التفاصيل و«عن التطبيق»، لأن المستخدم بيختار
/// ترجمة باسمها مش برقم إصدارها. والاسم كله من `meta.json`.
String translationRowLabel(TranslationMeta meta) =>
    '${translationLanguageAr(meta.language)} · ${meta.publisher}';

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
