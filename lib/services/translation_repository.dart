import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quran_fi/services/api.dart';

/// ترجمة آية واحدة كما ترجع من الخادم: نص واحد لكل آية بالترتيب.
typedef ChapterTranslation = List<String>;

/// يشيل وسوم الترجمة اللي بترجع من الخادم (`<sup foot_note=...>1</sup>`)
/// ويحوّلها لنص نضيف يتعرض تحت الآية.
///
/// القاعدة: أي وسم HTML بيتشال، والمسافات المتكررة بتتوحّد، والنص بيتقصّر من
/// الأطراف. الحواشي (أرقام مرتفعة) بتتشال لأن مكانها مش في قراءة الآية.
String stripTranslationMarkup(String raw) {
  var text = raw.replaceAll(RegExp(r'<sup[^>]*>.*?</sup>', dotAll: true), '');
  text = text.replaceAll(RegExp(r'<[^>]+>'), '');
  text = text.replaceAll('&amp;', '&').replaceAll('&quot;', '"');
  text = text.replaceAll('&lt;', '<').replaceAll('&gt;', '>');
  text = text.replaceAll(RegExp(r'\s+'), ' ');
  return text.trim();
}

/// طبقة الترجمة: بتجيب ترجمة سورة كاملة من نفس خادم التطبيق وتخزّنها محليًا.
///
/// التخزين مفتاحه `tr_{الترجمة}_{السورة}`، فالترجمة بتتحمّل مرة واحدة وتفضل
/// متاحة بدون إنترنت بعدها. مفيش ترجمة افتراضية محروقة: المترجم بيتحدد من
/// الإعدادات، واللي بيتنشر لازم تكون رخصته بتسمح بإعادة التوزيع.
class TranslationRepository {
  TranslationRepository({
    http.Client? client,
    Future<SharedPreferences> Function()? prefs,
  })  : _client = client,
        _prefs = prefs ?? SharedPreferences.getInstance;

  final http.Client? _client;
  final Future<SharedPreferences> Function() _prefs;

  static String cacheKey(int translationId, int surah) =>
      'tr_${translationId}_$surah';

  /// يرجّع ترجمة السورة بالترتيب. بيرمي [ApiException] لو الشبكة فشلت.
  Future<ChapterTranslation> chapter({
    required int translationId,
    required int surah,
    bool forceRefresh = false,
  }) async {
    final prefs = await _prefs();
    final key = cacheKey(translationId, surah);
    if (!forceRefresh) {
      final cached = prefs.getStringList(key);
      if (cached != null && cached.isNotEmpty) return cached;
    }
    final url = Uri.parse(
      '$baseURL/quran/translations/$translationId?chapter_number=$surah',
    );
    final response = await apiGet(url, client: _client);
    if (response.statusCode != 200) {
      throw ApiException(ApiErrorKind.server, '$url -> ${response.statusCode}');
    }
    final List<String> texts;
    try {
      final items = jsonDecode(response.body)['translations'] as List<dynamic>;
      texts = <String>[
        for (final item in items)
          stripTranslationMarkup((item as Map)['text'] as String? ?? ''),
      ];
    } catch (error) {
      throw ApiException(ApiErrorKind.parse, error.toString());
    }
    if (texts.isNotEmpty) await prefs.setStringList(key, texts);
    return texts;
  }

  /// يمسح نسخة مخزّنة (للاختبار أو لإعادة التحميل).
  Future<void> clearCache(int translationId, int surah) async {
    final prefs = await _prefs();
    await prefs.remove(cacheKey(translationId, surah));
  }
}
