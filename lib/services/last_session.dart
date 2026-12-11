import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// آخر نقطة تشغيل: إيه اللي كان بيتسمع وفين وقف.
///
/// عيب ع٢ (أحمد، ١.٠.٣): «آخر تشغيل مش بيرجع بعد إعادة الفتح». الموضع كان
/// محفوظًا لكل سورة على حدة، لكن مفيش حاجة بتتذكّر السورة نفسها، فالتطبيق
/// بيفتح على الرئيسية فاضية وكأنه أول مرة.
class LastSession {
  const LastSession({
    required this.surahId,
    required this.surahTitle,
    required this.arabicTitle,
    required this.positionMs,
    required this.updatedAtMs,
    this.reciterId,
    this.totalMs,
  });

  final int surahId;
  final String surahTitle;
  final String arabicTitle;
  final int positionMs;
  final int updatedAtMs;
  final int? reciterId;
  final int? totalMs;

  Duration get position => Duration(milliseconds: positionMs);

  /// النسبة المسموعة، أو null لو المدة مش معروفة.
  double? get fraction => (totalMs != null && totalMs! > 0)
      ? (positionMs / totalMs!).clamp(0.0, 1.0)
      : null;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'surahId': surahId,
        'surahTitle': surahTitle,
        'arabicTitle': arabicTitle,
        'positionMs': positionMs,
        'updatedAtMs': updatedAtMs,
        if (reciterId != null) 'reciterId': reciterId,
        if (totalMs != null) 'totalMs': totalMs,
      };

  static LastSession? fromJson(Map<String, dynamic> json) {
    final id = json['surahId'];
    if (id is! int) return null;
    return LastSession(
      surahId: id,
      surahTitle: (json['surahTitle'] as String?) ?? '',
      arabicTitle: (json['arabicTitle'] as String?) ?? '',
      positionMs: (json['positionMs'] as int?) ?? 0,
      updatedAtMs: (json['updatedAtMs'] as int?) ?? 0,
      reciterId: json['reciterId'] as int?,
      totalMs: json['totalMs'] as int?,
    );
  }
}

/// تخزين آخر نقطة تشغيل في `SharedPreferences`.
class LastSessionStore {
  LastSessionStore({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String prefsKey = 'lastSession';

  final Future<SharedPreferences> Function() _prefs;

  Future<LastSession?> load() async {
    final prefs = await _prefs();
    final raw = prefs.getString(prefsKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return LastSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // تخزين قديم أو تالف: نسيبه ونبدأ من جديد بدل ما نكسر الفتح.
      return null;
    }
  }

  Future<void> save(LastSession session) async {
    final prefs = await _prefs();
    await prefs.setString(prefsKey, jsonEncode(session.toJson()));
  }

  Future<void> clear() async {
    final prefs = await _prefs();
    await prefs.remove(prefsKey);
  }

  /// R6: قائمة التشغيل كانت بتضيع بعد إعادة فتح التطبيق (السورة والقارئ
  /// والموضع بيتحفظوا والقائمة لأ)، فالمستخدم بيبني قائمة ويرجع يلاقي عنصر
  /// واحد. بنحفظ الأرقام بالترتيب جنب الـsession.
  static const String playlistKey = 'playlistOrder';

  Future<List<int>> loadPlaylist() async {
    final prefs = await _prefs();
    final raw = prefs.getStringList(playlistKey) ?? const <String>[];
    final ids = <int>[];
    for (final item in raw) {
      final id = int.tryParse(item);
      if (id != null) ids.add(id);
    }
    return ids;
  }

  Future<void> savePlaylist(List<int> surahIds) async {
    final prefs = await _prefs();
    await prefs.setStringList(
        playlistKey, surahIds.map((id) => id.toString()).toList());
  }
}
