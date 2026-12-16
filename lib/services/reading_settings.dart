import 'package:shared_preferences/shared_preferences.dart';

/// شكل علامة المتابعة (الآية اللي بتتقرا) — مواصفات التصميم §١٩٫٢.
enum VerseHighlightStyle {
  /// لون الآية نفسها بلون التمييز، ومن غير أي عنصر زيادة (الافتراضي).
  color,

  /// شريط ٣dp في الهامش الأيمن بطول أسطر الآية.
  margin,

  /// الاتنين مع بعض.
  both,
}

/// شكل علامة المتابعة المخزَّن في الإعدادات.
///
/// التخزين القديم كان `fill` و`underline`؛ `fill` هو نفسه «لون الآية» في
/// التصميم الجديد، و`underline` اتشال من التصميم فبيرجع للافتراضي بدل ما
/// نعرض شكل مش موجود.
VerseHighlightStyle verseHighlightStyleFrom(String? raw) => switch (raw) {
      'margin' => VerseHighlightStyle.margin,
      'both' => VerseHighlightStyle.both,
      _ => VerseHighlightStyle.color,
    };

/// إعدادات القراءة: تشغيل آية-آية وشكل التعليم.
///
/// بتتخزن في نفس ملف الإعدادات، وبتتقري في صفحة القراءة عند الفتح.
class ReadingSettings {
  const ReadingSettings({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  final Future<SharedPreferences> Function() _prefs;

  static const String versePlaybackKey = 'versePlaybackEnabled';
  static const String highlightKey = 'verseHighlightStyle';

  /// وضع كلمة-كلمة: كل كلمة بتتقرا لوحدها وبتتعلَّم في الصفحة.
  ///
  /// الافتراضي مفتوح زي مواصفات التصميم §١٩٫٦ («تمييز الكلمة أثناء التلاوة»
  /// مفعّل). الصوت بيفضل صوت القارئ المختار؛ التمييز بس هو اللي بيتحرّك.
  static const String wordByWordKey = 'wordByWordEnabled';

  /// الترجمة المختارة — مفتاح المجلد جوه `assets/translations/`.
  ///
  /// الاختيار نفسه مش قائمة مكتوبة في الكود: الشاشة بتعرض اللي في الأصول،
  /// والقيمة دي بتتخزن، ولو الترجمة اتشالت من الأصول بنرجع للافتراضي بدل ما
  /// نعرض نص مش موجود.
  static const String translationKeyPref = 'translationKey';

  Future<String?> translationKey() async {
    final prefs = await _prefs();
    return prefs.getString(translationKeyPref);
  }

  Future<void> setTranslationKey(String key) async {
    final prefs = await _prefs();
    await prefs.setString(translationKeyPref, key);
  }

  Future<bool> versePlaybackEnabled() async {
    final prefs = await _prefs();
    return prefs.getBool(versePlaybackKey) ?? true;
  }

  Future<void> setVersePlaybackEnabled(bool value) async {
    final prefs = await _prefs();
    await prefs.setBool(versePlaybackKey, value);
  }

  Future<bool> wordByWordEnabled() async {
    final prefs = await _prefs();
    return prefs.getBool(wordByWordKey) ?? true;
  }

  Future<void> setWordByWordEnabled(bool value) async {
    final prefs = await _prefs();
    await prefs.setBool(wordByWordKey, value);
  }

  Future<VerseHighlightStyle> highlightStyle() async {
    final prefs = await _prefs();
    return verseHighlightStyleFrom(prefs.getString(highlightKey));
  }

  Future<void> setHighlightStyle(VerseHighlightStyle style) async {
    final prefs = await _prefs();
    await prefs.setString(highlightKey, style.name);
  }
}
