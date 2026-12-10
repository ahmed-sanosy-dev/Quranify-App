import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// تفسير الآيات (مصحف بالتفسير).
///
/// المصدر: `spa5k/tafsir_api` بإصدار «التفسير الميسر» العربي، ورخصة المستودع
/// MIT كما يعلنها GitHub API (فحص ١٠ ديسمبر ٢٠٢٦). النص ما بيتعدّلش، وبيتنزّل
/// عند الطلب ويتخزّن محليًا، فلا يكبر التطبيق ولا يحتاج إنترنت بعد أول فتح.
class TafsirRepository {
  TafsirRepository({http.Client? client, this.edition = defaultEdition})
      : _client = client ?? http.Client();

  static const String defaultEdition = 'ar-tafsir-muyassar';

  /// الاسم اللي يظهر للمستخدم مع النص.
  static const String editionLabel = 'التفسير الميسر';

  /// سطر الإسناد اللي يظهر في نهاية كل تفسير وفي «عن التطبيق».
  static const String attribution =
      'التفسير الميسر — spa5k/tafsir_api (MIT)';

  final http.Client _client;
  final String edition;

  static String _url(String edition, int surah, int ayah) =>
      'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/'
      '$edition/$surah/$ayah.json';

  static String cacheKey(int surah, int ayah) => 'tafsir:$surah:$ayah';

  /// تفسير آية واحدة. بيرجّع null لو تعذّر التنزيل ومفيش نسخة محفوظة.
  Future<String?> tafsirFor(int surah, int ayah) async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(cacheKey(surah, ayah));
    if (cached != null && cached.isNotEmpty) return cached;
    try {
      final response = await _client.get(Uri.parse(_url(edition, surah, ayah)));
      if (response.statusCode != 200) return null;
      // نقرأ البايتات كـUTF-8 صريح، لأن الترويسة قد لا تذكر الترميز.
      final decoded = jsonDecode(utf8.decode(response.bodyBytes))
          as Map<String, dynamic>;
      final text = (decoded['text'] as String?)?.trim();
      if (text == null || text.isEmpty) return null;
      await prefs.setString(cacheKey(surah, ayah), text);
      return text;
    } on Exception {
      return null;
    }
  }
}
