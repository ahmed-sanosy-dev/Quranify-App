import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/services/reading_settings.dart';

/// اختيار الترجمة اللي تحت الآية وفي صورة المشاركة.
///
/// **قرار المستخدم (٢١ ديسمبر ٢٠٢٦):** تطبيق قرآن عربي من غير اختيار صريح من
/// المستخدم يبدأ بالعربي، مش بالإنجليزي. والاختيار العربي هو «المختصر في
/// التفسير» — تفسير مختصر تحت الآية، مش ترجمة.
///
/// **الترخيص:** النص **مش محزوم** في التطبيق. بيتنزّل عند الطلب ويتخزّن
/// محليًا، زي التفسير الميسر بالظبط (`TafsirRepository`)، من نفس المصدر اللي
/// التطبيق بيستخدمه أصلًا (`spa5k/tafsir_api`، رخصة المستودع MIT كما يعلنها
/// GitHub API — فحص ٢١ ديسمبر ٢٠٢٦). النص من مركز تفسير للدراسات القرآنية
/// عبر QUL، المورد ٢٥١. يعني مفيش إعادة توزيع لنص مرخّص جوه الحزمة.
const String kDefaultTranslationKey = 'ar_tafsir_mukhtasar';

/// معرّف الطبعة عند المزوّد (`spa5k/tafsir_api`).
const String kArabicMukhtasarEdition = 'ar-tafsir-al-mukhtasar';

/// بيانات «المختصر في التفسير» — مكتوبة هنا لأنها مش من أصل في الحزمة.
const TranslationMeta kArabicMukhtasarMeta = TranslationMeta(
  key: kDefaultTranslationKey,
  title: 'المختصر في التفسير',
  publisher: 'مركز تفسير للدراسات القرآنية',
  version: '1.2.3',
  direction: 'rtl',
  language: 'ar',
  source: 'https://qul.tarteel.ai/resources/tafsir/251',
  surahs: 114,
  ayat: 6236,
);

/// هل الاختيار ده بيتنزّل عند الطلب (مش محزوم)؟
bool isRemoteTranslation(String key) => key == kDefaultTranslationKey;

/// بيانات الاختيار: العربي من الثابت فوق، وأي اختيار تاني من `meta.json`
/// المحزوم. مفيش قائمة مكتوبة في الكود — الحزمة هي المصدر.
Future<TranslationMeta> translationChoiceMeta(String key) async {
  if (isRemoteTranslation(key)) return kArabicMukhtasarMeta;
  return BundledTranslation(key: key).meta();
}

/// كل الاختيارات المتاحة للمستخدم: العربي الأول (الافتراضي)، وبعده المحزوم.
Future<List<TranslationMeta>> translationChoices() async {
  final bundled = await BundledTranslations().available();
  return <TranslationMeta>[
    kArabicMukhtasarMeta,
    for (final meta in bundled)
      if (meta.key != kDefaultTranslationKey) meta,
  ];
}

/// نص آية واحدة بالاختيار المطلوب. `null` = مفيش نص (شبكة وقعت ومفيش كاش).
class TranslationSource {
  TranslationSource({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static String cacheKey(int surah, int ayah) =>
      'translation:$kArabicMukhtasarEdition:$surah:$ayah';

  static String url(int surah, int ayah) =>
      'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/'
      '$kArabicMukhtasarEdition/$surah/$ayah.json';

  static String surahCacheKey(int surah) =>
      'translation-surah:$kArabicMukhtasarEdition:$surah';

  static String surahUrl(int surah) =>
      'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/'
      '$kArabicMukhtasarEdition/$surah.json';

  /// تفسير سورة كاملة في طلب واحد — لشاشة السورة اللي بتعرض تحت كل آية.
  /// طلب لكل آية (٢٨٦ طلب في البقرة) مش مقبول؛ المزوّد بيقدّم ملف السورة.
  Future<Map<int, TranslatedVerse>?> surahTexts(int surah) async {
    final prefs = await SharedPreferences.getInstance();
    String? raw = prefs.getString(surahCacheKey(surah));
    if (raw == null || raw.isEmpty) {
      try {
        final response = await _client.get(Uri.parse(surahUrl(surah)));
        if (response.statusCode != 200) return null;
        raw = utf8.decode(response.bodyBytes);
        await prefs.setString(surahCacheKey(surah), raw);
      } on Exception {
        return null;
      }
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final out = <int, TranslatedVerse>{};
      for (final item in decoded) {
        final map = item as Map<String, dynamic>;
        final ayah = map['ayah'] as int?;
        final text = (map['text'] as String?)?.trim();
        if (ayah == null || text == null || text.isEmpty) continue;
        out[ayah] = TranslatedVerse(text: text);
      }
      return out;
    } on Exception {
      return null;
    }
  }

  /// النص للاختيار المطلوب: المحزوم فوري، والعربي بيتنزّل ويتخزّن.
  Future<TranslatedVerse?> verse(String key, int surah, int ayah) async {
    if (!isRemoteTranslation(key)) {
      return BundledTranslation(key: key).verse(surah, ayah);
    }
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(cacheKey(surah, ayah));
    if (cached != null && cached.isNotEmpty) {
      return TranslatedVerse(text: cached);
    }
    try {
      final response = await _client.get(Uri.parse(url(surah, ayah)));
      if (response.statusCode != 200) return null;
      // UTF-8 صريح: الترويسة مش بتذكر الترميز دايمًا.
      final decoded =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final text = (decoded['text'] as String?)?.trim();
      if (text == null || text.isEmpty) return null;
      await prefs.setString(cacheKey(surah, ayah), text);
      return TranslatedVerse(text: text);
    } on Exception {
      return null;
    }
  }
}

/// الاختيار المخزّن، والافتراضي عربي لو المستخدم ما اختارش.
Future<String> selectedTranslationKey() async {
  final stored = await const ReadingSettings().translationKey();
  final key = (stored == null || stored.isEmpty) ? kDefaultTranslationKey : stored;
  return key;
}
