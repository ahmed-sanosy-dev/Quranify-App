import 'package:shared_preferences/shared_preferences.dart';

/// حفظ آية واحدة (مش سورة) — للزر «حفظ» في قائمة الآية.
///
/// بيتخزن كقائمة نصوص `"سورة:آية"` في نفس ملف الإعدادات، ومفيش أي حالة في
/// الذاكرة تعتمد على الترتيب.
class VerseFavorites {
  const VerseFavorites();

  static const String _key = 'verseFavorites';

  static String keyFor(int surah, int ayah) => '$surah:$ayah';

  Future<Set<String>> load() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_key) ?? const <String>[]).toSet();
  }

  Future<bool> contains(int surah, int ayah) async =>
      (await load()).contains(keyFor(surah, ayah));

  /// يضيف أو يشيل الآية. بيرجع `true` لو بقت محفوظة.
  Future<bool> toggle(int surah, int ayah) async {
    final prefs = await SharedPreferences.getInstance();
    final keys = (prefs.getStringList(_key) ?? const <String>[]).toSet();
    final key = keyFor(surah, ayah);
    final added = keys.add(key);
    if (!added) keys.remove(key);
    final sorted = keys.toList()
      ..sort((a, b) {
        final pa = a.split(':');
        final pb = b.split(':');
        final sa = int.tryParse(pa.first) ?? 0;
        final sb = int.tryParse(pb.first) ?? 0;
        if (sa != sb) return sa.compareTo(sb);
        return (int.tryParse(pa.last) ?? 0)
            .compareTo(int.tryParse(pb.last) ?? 0);
      });
    await prefs.setStringList(_key, sorted);
    return added;
  }
}
