import 'dart:convert';

import 'package:flutter/services.dart';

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
  });

  final int id;
  final String title;
  final List<AzkarItem> items;
}

/// يقرأ أذكار المستودع المعتمد كما هي بلا أي تعديل.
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
      return AzkarSection(
        id: (map['id'] as int?) ?? 0,
        title: (map['title'] as String?) ?? '',
        items: items,
      );
    }).toList();
  }
}
