// موضع القراءة في المصحف: آخر صفحة، العلامات المرجعية، وحجم الخط.
//
// عيب R1-١ (١١ ديسمبر ٢٠٢٦): «صفحات» كانت تفتح صفحة ١ دايمًا، لأن مفيش أي
// تخزين للموضع في الكود أصلًا. كل الدوال هنا بتبلع فشل التخزين وترجّع القيمة
// الافتراضية، عشان الاختبارات على سطح المكتب ما تفشلش من غير قناة تخزين.

import 'package:shared_preferences/shared_preferences.dart';

class MushafPosition {
  static const String pageKey = 'mushaf_last_page';
  static const String bookmarksKey = 'mushaf_bookmarks';
  static const String scaleKey = 'mushaf_font_scale';

  static const double minScale = 0.8;
  static const double maxScale = 1.6;

  /// آخر صفحة وقف عليها المستخدم، أو ١ لو مفيش حاجة محفوظة.
  static Future<int> lastPage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final page = prefs.getInt(pageKey) ?? 1;
      return page < 1 ? 1 : page;
    } catch (_) {
      return 1;
    }
  }

  static Future<void> savePage(int page) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(pageKey, page);
    } catch (_) {
      // مفيش تخزين متاح: القراءة تكمل من غير حفظ.
    }
  }

  static Future<List<int>> bookmarks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList(bookmarksKey) ?? const <String>[];
      return saved.map(int.tryParse).whereType<int>().toList()..sort();
    } catch (_) {
      return <int>[];
    }
  }

  static Future<bool> isBookmarked(int page) async =>
      (await bookmarks()).contains(page);

  /// ترجّع الحالة الجديدة: true لو الصفحة بقت معلّمة.
  static Future<bool> toggleBookmark(int page) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved =
          (prefs.getStringList(bookmarksKey) ?? const <String>[]).toList();
      final added = !saved.contains('$page');
      if (added) {
        saved.add('$page');
      } else {
        saved.remove('$page');
      }
      await prefs.setStringList(bookmarksKey, saved);
      return added;
    } catch (_) {
      return false;
    }
  }

  static Future<double> fontScale() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getDouble(scaleKey) ?? 1.0).clamp(minScale, maxScale);
    } catch (_) {
      return 1.0;
    }
  }

  static Future<void> saveFontScale(double scale) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(scaleKey, scale.clamp(minScale, maxScale));
    } catch (_) {
      // مفيش تخزين متاح.
    }
  }
}
