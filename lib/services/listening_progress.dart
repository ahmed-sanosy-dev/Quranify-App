// ignore_for_file: deprecated_member_use
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// تقدّم الاستماع لسورة واحدة (FR-30).
///
/// يُخزَّن موضع الوقوف وآخر آية وصلها المستخدم، لأن نموذج هدف الختمة نفسه
/// (بالأجزاء أو الصفحات أو الدقائق) لم يُعتمد بعد. التخزين لا يعتمد على وحدة
/// الهدف، فأي نموذج يُبنى فوقه لاحقًا.
class SurahProgress {
  const SurahProgress({
    required this.surahId,
    required this.positionMs,
    required this.updatedAtMs,
    this.lastAyah,
    this.totalMs,
  });

  final int surahId;
  final int positionMs;
  final int updatedAtMs;
  final int? lastAyah;
  final int? totalMs;

  /// نسبة ما سُمع من السورة، أو null لو المدة الكلية غير معروفة.
  double? get fraction => (totalMs != null && totalMs! > 0)
      ? (positionMs / totalMs!).clamp(0.0, 1.0)
      : null;

  bool get isFinished =>
      totalMs != null && totalMs! > 0 && positionMs >= totalMs! - 2000;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'surahId': surahId,
        'positionMs': positionMs,
        'updatedAtMs': updatedAtMs,
        if (lastAyah != null) 'lastAyah': lastAyah,
        if (totalMs != null) 'totalMs': totalMs,
      };

  static SurahProgress fromJson(Map<String, dynamic> json) => SurahProgress(
        surahId: json['surahId'] as int,
        positionMs: (json['positionMs'] as int?) ?? 0,
        updatedAtMs: (json['updatedAtMs'] as int?) ?? 0,
        lastAyah: json['lastAyah'] as int?,
        totalMs: json['totalMs'] as int?,
      );
}

/// مخزن تقدّم الاستماع: صف واحد لكل سورة، يُحدَّث في مكانه.
class ListeningProgressStore extends ChangeNotifier {
  ListeningProgressStore({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String prefsKey = 'listeningProgress';

  final Future<SharedPreferences> Function() _prefs;
  final Map<int, SurahProgress> _bySurah = <int, SurahProgress>{};

  /// كل السور التي بدأ سماعها، الأحدث أولًا.
  List<SurahProgress> get all {
    final list = _bySurah.values.toList()
      ..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    return List<SurahProgress>.unmodifiable(list);
  }

  SurahProgress? forSurah(int surahId) => _bySurah[surahId];

  int get startedCount => _bySurah.length;

  int get finishedCount => _bySurah.values.where((p) => p.isFinished).length;

  /// مجموع ما سُمع بالمللي ثانية (لسور عُرفت مدتها).
  int get listenedMs => _bySurah.values
      .where((p) => p.totalMs != null)
      .fold(0, (sum, p) => sum + p.positionMs);

  Future<void> load() async {
    final prefs = await _prefs();
    final raw = prefs.getStringList(prefsKey) ?? const <String>[];
    _bySurah
      ..clear()
      ..addEntries(
        raw.map((item) {
          final progress =
              SurahProgress.fromJson(jsonDecode(item) as Map<String, dynamic>);
          return MapEntry(progress.surahId, progress);
        }),
      );
    notifyListeners();
  }

  /// يحفظ موضع الوقوف. الموضع الأقدم لا يكتب فوق الأحدث لنفس السورة.
  Future<void> save({
    required int surahId,
    required int positionMs,
    int? lastAyah,
    int? totalMs,
    int? updatedAtMs,
  }) async {
    final now = updatedAtMs ?? DateTime.now().millisecondsSinceEpoch;
    _bySurah[surahId] = SurahProgress(
      surahId: surahId,
      positionMs: positionMs,
      updatedAtMs: now,
      lastAyah: lastAyah,
      totalMs: totalMs,
    );
    notifyListeners();
    await _save();
  }

  /// يمسح تقدّم سورة واحدة.
  Future<void> clear(int surahId) async {
    _bySurah.remove(surahId);
    notifyListeners();
    await _save();
  }

  /// يمسح كل التقدّم.
  Future<void> clearAll() async {
    _bySurah.clear();
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    final prefs = await _prefs();
    await prefs.setStringList(
      prefsKey,
      _bySurah.values.map((p) => jsonEncode(p.toJson())).toList(),
    );
  }
}
