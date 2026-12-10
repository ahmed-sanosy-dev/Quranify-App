import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// تقدّم قراءة الأذكار: عدّاد لكل ذكر وعلامة «تم» لكل ذكر تمت قراءته.
///
/// يُحفظ محليًا تحت المفتاح [prefsKey] ويرجع بعد إعادة تشغيل التطبيق.
/// المفتاح لكل ذكر هو `<رقم القسم>:<رقم الذكر داخل القسم>`.
class AzkarProgress {
  AzkarProgress({Map<String, int>? counts, Set<String>? done})
      : counts = counts ?? <String, int>{},
        done = done ?? <String>{};

  static const String prefsKey = 'azkarProgress';

  final Map<String, int> counts;
  final Set<String> done;

  static String keyOf(int sectionId, int index) => '$sectionId:$index';

  int countOf(int sectionId, int index) =>
      counts[keyOf(sectionId, index)] ?? 0;

  bool isDone(int sectionId, int index) => done.contains(keyOf(sectionId, index));

  /// عدد الأذكار المعلَّمة في قسم كامل.
  int doneInSection(int sectionId) =>
      done.where((k) => k.startsWith('$sectionId:')).length;

  Future<void> increment(int sectionId, int index) async {
    final key = keyOf(sectionId, index);
    counts[key] = (counts[key] ?? 0) + 1;
    await save();
  }

  /// ينقص العدّاد واحدًا ولا ينزل تحت صفر.
  Future<void> decrement(int sectionId, int index) async {
    final key = keyOf(sectionId, index);
    final value = (counts[key] ?? 0) - 1;
    counts[key] = value < 0 ? 0 : value;
    await save();
  }

  /// تصفير ذكر واحد: العدّاد يرجع صفر وعلامة «تم» تتشال.
  Future<void> resetZikr(int sectionId, int index) async {
    final key = keyOf(sectionId, index);
    counts.remove(key);
    done.remove(key);
    await save();
  }

  /// تصفير قسم كامل دفعة واحدة (طلب أحمد: بدل ذكر ذكر).
  Future<void> resetSection(int sectionId) async {
    final prefix = '$sectionId:';
    counts.removeWhere((key, _) => key.startsWith(prefix));
    done.removeWhere((key) => key.startsWith(prefix));
    await save();
  }

  Future<void> toggleDone(int sectionId, int index) async {
    final key = keyOf(sectionId, index);
    if (!done.remove(key)) done.add(key);
    await save();
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      prefsKey,
      jsonEncode(<String, Object>{
        'counts': counts,
        'done': done.toList(),
      }),
    );
  }

  static Future<AzkarProgress> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(prefsKey);
    if (raw == null || raw.isEmpty) return AzkarProgress();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final counts = <String, int>{};
      (map['counts'] as Map<String, dynamic>? ?? const {})
          .forEach((k, v) => counts[k] = (v as num).toInt());
      final done = <String>{};
      for (final key in (map['done'] as List<dynamic>? ?? const [])) {
        done.add(key as String);
      }
      return AzkarProgress(counts: counts, done: done);
    } catch (_) {
      // ملف تقدّم تالف لا يمنع فتح الشاشة.
      return AzkarProgress();
    }
  }
}
