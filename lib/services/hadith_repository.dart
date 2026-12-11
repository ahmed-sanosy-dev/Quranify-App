import 'dart:convert';

import 'package:flutter/services.dart';

/// حديث واحد كما هو في المصدر: بلا تعديل ولا اقتطاع.
class HadithItem {
  const HadithItem({
    required this.collectionId,
    required this.number,
    required this.text,
  });

  final String collectionId;
  final int number;
  final String text;
}

/// كتاب أحاديث (مجموعة) وعدد أحاديثه.
class HadithCollection {
  const HadithCollection({
    required this.id,
    required this.name,
    required this.count,
  });

  final String id;
  final String name;
  final int count;
}

/// مكتبة الأحاديث: المجموعات والأحاديث وفهرس بحث جاهز.
///
/// الفهرس بيتحسب مرة واحدة عند التحميل، عشان البحث ما يعيدش تطبيع ١٩١١ نص
/// مع كل حرف يكتبه المستخدم.
class HadithLibrary {
  HadithLibrary({
    required this.collections,
    required this.items,
    required List<String> searchIndex,
  }) : _searchIndex = searchIndex;

  final List<HadithCollection> collections;
  final List<HadithItem> items;
  final List<String> _searchIndex;

  String collectionName(String id) {
    for (final collection in collections) {
      if (collection.id == id) return collection.name;
    }
    return id;
  }

  /// بحث نصي في الأحاديث، مع تثبيت مجموعة لو اتحددت.
  List<HadithItem> search(String query, {String? collectionId}) {
    final trimmed = query.trim();
    final needle = normalizeArabicForSearch(trimmed);
    final results = <HadithItem>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (collectionId != null && item.collectionId != collectionId) continue;
      if (needle.isEmpty || _searchIndex[i].contains(needle)) {
        results.add(item);
      }
    }
    return results;
  }
}

/// تطبيع عربي للبحث: يشيل التشكيل والتطويل ويوحّد الألف والياء والتاء المربوطة.
///
/// ده بحث نصي فقط، والنص المعروض نفسه ما بيتغيّرش أبدًا.
String normalizeArabicForSearch(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    // التشكيل: الفتحة والضمة والكسرة والسكون والشدة والتنوين والألف الخنجرية
    // وعلامات الوقف والمدّ.
    if ((rune >= 0x064B && rune <= 0x065F) ||
        rune == 0x0670 ||
        (rune >= 0x06D6 && rune <= 0x06ED) ||
        rune == 0x0640 ||
        rune == 0x0610 ||
        (rune >= 0x0612 && rune <= 0x061A)) {
      continue;
    }
    switch (rune) {
      case 0x0623: // أ
      case 0x0625: // إ
      case 0x0622: // آ
      case 0x0671: // ٱ
        buffer.writeCharCode(0x0627);
        break;
      case 0x0649: // ى
        buffer.writeCharCode(0x064A);
        break;
      case 0x0629: // ة
        buffer.writeCharCode(0x0647);
        break;
      default:
        buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// يقرأ الأحاديث المخزّنة مع التطبيق (بتشتغل بلا إنترنت).
///
/// المصدر: fawazahmed0/hadith-api على GitHub، ترخيص Unlicense (ملك عام)،
/// نُسخت النصوص حرفيًا إلى `assets/hadith/hadith.json` بلا تعديل. الإسناد
/// مطلوب في «عن التطبيق» وفي `docs/asset-register.md`.
class HadithRepository {
  const HadithRepository({AssetBundle? bundle, this.assetPath = defaultAsset})
      : _bundle = bundle;

  static const String defaultAsset = 'assets/hadith/hadith.json';
  static const String sourceName = 'fawazahmed0/hadith-api';
  static const String sourceUrl = 'https://github.com/fawazahmed0/hadith-api';
  static const String licence = 'Unlicense (ملك عام)';

  final AssetBundle? _bundle;
  final String assetPath;

  Future<HadithLibrary> load() async {
    final bundle = _bundle ?? rootBundle;
    final raw = await bundle.loadString(assetPath);
    final decoded = json.decode(raw) as Map<String, dynamic>;

    final collections = <HadithCollection>[];
    for (final entry in (decoded['collections'] as List<dynamic>)) {
      final map = entry as Map<String, dynamic>;
      collections.add(HadithCollection(
        id: map['id'] as String,
        name: map['name'] as String,
        count: map['count'] as int,
      ));
    }

    final items = <HadithItem>[];
    final searchIndex = <String>[];
    for (final entry in (decoded['hadiths'] as List<dynamic>)) {
      final map = entry as Map<String, dynamic>;
      final text = map['t'] as String;
      items.add(HadithItem(
        collectionId: map['c'] as String,
        number: map['n'] as int,
        text: text,
      ));
      searchIndex.add(normalizeArabicForSearch(text));
    }

    return HadithLibrary(
      collections: collections,
      items: items,
      searchIndex: searchIndex,
    );
  }
}
