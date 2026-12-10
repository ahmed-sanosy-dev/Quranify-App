import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:quran_fi/consts/azkar_titles_ar.dart';

/// ذكر واحد: النص العربي المشكول، والنقل اللاتيني، والترجمة.
class AzkarItem {
  const AzkarItem({
    required this.arabic,
    required this.transliteration,
    required this.translation,
  });

  final String arabic;
  final String transliteration;
  final String translation;
}

/// قسم من الأذكار (مثل: أذكار الصباح).
class AzkarSection {
  const AzkarSection({
    required this.id,
    required this.title,
    required this.items,
    this.arabicTitle = '',
  });

  final int id;

  /// اسم القسم كما هو في المصدر بالإنجليزية. لا يُعدَّل، ويُعرض سطر إسناد صغير.
  final String title;

  /// عنوان القسم بالعربية، ترجمة أمينة للمعنى (قرار أحمد، ١٠ ديسمبر ٢٠٢٦).
  final String arabicTitle;

  final List<AzkarItem> items;

  /// ما يُعرض عنوانًا: العربي إن وُجد، وإلا الأصل الإنجليزي.
  String get displayTitle => arabicTitle.isEmpty ? title : arabicTitle;
}

/// يقرأ أذكار المستودع المعتمد كما هي بلا أي تعديل، ويضيف عنوانًا عربيًا للقسم
/// من `lib/consts/azkar_titles_ar.dart` مع إبقاء الاسم الأصلي للإسناد.
///
/// المصدر: SakinaDevGroup/dua-azkar-translation-transliteration، ملف
/// `data/english/azkar-english-translation-transliteration.json`، ترخيص CC BY 4.0.
/// الملف منسوخ حرفيًا إلى `assets/azkar/azkar-en.json`، والنصوص لا تُعدَّل ولا
/// تُقتطع. الإسناد المطلوب في «عن التطبيق» وفي `docs/asset-register.md`.
class AzkarRepository {
  const AzkarRepository({AssetBundle? bundle, this.assetPath = defaultAsset})
      : _bundle = bundle;

  static const String defaultAsset = 'assets/azkar/azkar-en.json';
  static const String sourceUrl =
      'https://github.com/SakinaDevGroup/dua-azkar-translation-transliteration';

  final AssetBundle? _bundle;
  final String assetPath;

  Future<List<AzkarSection>> load() async {
    final raw = await (_bundle ?? rootBundle).loadString(assetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final sections = decoded['items'] as List<dynamic>;
    return sections.map((section) {
      final map = section as Map<String, dynamic>;
      final items = (map['items'] as List<dynamic>).map((item) {
        final entry = item as Map<String, dynamic>;
        return AzkarItem(
          arabic: (entry['arabic'] as String?) ?? '',
          transliteration: (entry['transliteration'] as String?) ?? '',
          translation: (entry['translation'] as String?) ?? '',
        );
      }).toList();
      final id = (map['id'] as int?) ?? 0;
      return AzkarSection(
        id: id,
        title: (map['title'] as String?) ?? '',
        arabicTitle: azkarSectionTitlesAr[id] ?? '',
        items: items,
      );
    }).toList();
  }
}
