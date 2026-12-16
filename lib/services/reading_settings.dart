import 'package:shared_preferences/shared_preferences.dart';

/// شكل تعليم الآية اللي بتتقرا.
enum VerseHighlightStyle {
  /// خلفية بلون التطبيق (الافتراضي).
  fill,

  /// خط تحت الآية بس.
  underline,
}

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
  /// الافتراضي مقفول: الصوت بيبقى آية كاملة زي ما هو، وده اللي أحمد متعوّد
  /// عليه. اللي عايز المتابعة كلمة كلمة بيفتحه من الإعدادات.
  static const String wordByWordKey = 'wordByWordEnabled';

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
    return prefs.getBool(wordByWordKey) ?? false;
  }

  Future<void> setWordByWordEnabled(bool value) async {
    final prefs = await _prefs();
    await prefs.setBool(wordByWordKey, value);
  }

  Future<VerseHighlightStyle> highlightStyle() async {
    final prefs = await _prefs();
    final raw = prefs.getString(highlightKey);
    return raw == VerseHighlightStyle.underline.name
        ? VerseHighlightStyle.underline
        : VerseHighlightStyle.fill;
  }

  Future<void> setHighlightStyle(VerseHighlightStyle style) async {
    final prefs = await _prefs();
    await prefs.setString(highlightKey, style.name);
  }
}
