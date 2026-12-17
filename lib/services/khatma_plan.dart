import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';

/// وحدة هدف الختمة كما اعتمدها أحمد في ١٠ ديسمبر ٢٠٢٦: «خليه جزء و صفحة و آية».
enum KhatmaUnit {
  juz,
  page,
  ayah;

  /// عدد وحدات الختمة الكاملة بهذه الوحدة: ٣٠ جزءًا، ٦٠٤ صفحات، ٦٢٣٦ آية.
  int get targetCount => switch (this) {
        KhatmaUnit.juz => 30,
        KhatmaUnit.page => 604,
        KhatmaUnit.ayah => 6236,
      };

  String get arabicName => switch (this) {
        KhatmaUnit.juz => 'جزء',
        KhatmaUnit.page => 'صفحة',
        KhatmaUnit.ayah => 'آية',
      };

  /// صيغة العدد مع اسم الوحدة: ٣ أجزاء، ٦٠٤ صفحات، ٦٢٣٦ آية.
  String countLabel(int count) {
    final word = switch (this) {
      KhatmaUnit.juz => count == 1
          ? 'جزء'
          : count == 2
              ? 'جزءان'
              : count <= 10
                  ? 'أجزاء'
                  : 'جزءًا',
      KhatmaUnit.page => count == 1
          ? 'صفحة'
          : count == 2
              ? 'صفحتان'
              : count <= 10
                  ? 'صفحات'
                  : 'صفحة',
      KhatmaUnit.ayah => count == 1
          ? 'آية'
          : count == 2
              ? 'آيتان'
              : count <= 10
                  ? 'آيات'
                  : 'آية',
    };
    return '${arabicDigits(count)} $word';
  }
}

/// موضع بداية جزء أو صفحة: السورة ورقم الآية.
class KhatmaDivisionStart {
  const KhatmaDivisionStart({
    required this.index,
    required this.surah,
    required this.ayah,
  });

  final int index;
  final int surah;
  final int ayah;

  Map<String, dynamic> toJson() =>
      <String, dynamic>{'index': index, 'surah': surah, 'ayah': ayah};
}

/// حدود الأجزاء والصفحات من فهرس تنزيل، وحساب الإنجاز عليها.
///
/// المصدر: `quran-data.xml` من tanzil.net (CC BY 3.0)، منسوخ إلى
/// `assets/quran/divisions.json`، والبصمة في `docs/asset-register.md`.
class KhatmaDivisions {
  const KhatmaDivisions({
    required this.juzStarts,
    required this.pageStarts,
  });

  final List<KhatmaDivisionStart> juzStarts;
  final List<KhatmaDivisionStart> pageStarts;

  static const String defaultAsset = 'assets/quran/divisions.json';

  static Future<KhatmaDivisions> load({
    AssetBundle? bundle,
    String assetPath = defaultAsset,
  }) async {
    final raw = await (bundle ?? rootBundle).loadString(assetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    List<KhatmaDivisionStart> parse(String key) =>
        (decoded[key] as List<dynamic>).map((entry) {
          final map = entry as Map<String, dynamic>;
          return KhatmaDivisionStart(
            index: map['index'] as int,
            surah: map['surah'] as int,
            ayah: map['ayah'] as int,
          );
        }).toList(growable: false);
    return KhatmaDivisions(
      juzStarts: parse('juzs'),
      pageStarts: parse('pages'),
    );
  }

  /// عدد الوحدات المكتملة، بافتراض أن ما أُتمّ من كل سورة بادئة من أولها.
  ///
  /// [coveredAyahs] تعطي آخر آية وصلها المستخدم في كل سورة (١ يعني آية واحدة).
  /// الوحدة تُعدّ مكتملة إذا كانت آخر آية فيها داخل ما أُتمّ.
  int completedUnits(KhatmaUnit unit, Map<int, int> coveredAyahs) {
    if (unit == KhatmaUnit.ayah) {
      var total = 0;
      for (final value in coveredAyahs.values) {
        total += value;
      }
      return total.clamp(0, unit.targetCount);
    }
    final starts = unit == KhatmaUnit.juz ? juzStarts : pageStarts;
    var completed = 0;
    for (var i = 0; i < starts.length; i++) {
      final isLastUnit = i + 1 == starts.length;
      if (isLastUnit) {
        // آخر جزء/صفحة ينتهي بنهاية المصحف: يكفي أن تُقرأ الناس كاملة.
        if ((coveredAyahs[114] ?? 0) >= 6) completed++;
        continue;
      }
      final next = starts[i + 1];
      if ((coveredAyahs[next.surah] ?? 0) >= next.ayah) completed++;
    }
    return completed;
  }

  /// الجزء الذي تقع فيه آية معينة (١ إلى ٣٠).
  int juzOf(int surah, int ayah) {
    var juz = 1;
    for (final start in juzStarts) {
      if (start.surah < surah ||
          (start.surah == surah && start.ayah <= ayah)) {
        juz = start.index;
      }
    }
    return juz;
  }

  /// السورة التي تبدأ فيها صفحة معينة (١ إلى ٦٠٤).
  ///
  /// ١٧ ديسمبر ٢٠٢٦: الرئيسية محتاجة اسم السورة اللي الورد بيبدأ منها،
  /// وسطر «ورد اليوم» على شاشة السور محتاج نفس الحاجة. الدالة هنا مرة
  /// واحدة، والاتنين بيستخدموها — مش نسختين بتحسبوا نفس الرقم.
  int surahOfPage(int page) {
    var surah = 1;
    for (final start in pageStarts) {
      if (start.index <= page) surah = start.surah;
    }
    return surah;
  }

  /// الصفحة التي تقع فيها آية معينة (١ إلى ٦٠٤).
  int pageOf(int surah, int ayah) {
    var page = 1;
    for (final start in pageStarts) {
      if (start.surah < surah ||
          (start.surah == surah && start.ayah <= ayah)) {
        page = start.index;
      }
    }
    return page;
  }
}

/// خطة ختمة واحدة: الوحدة والهدف والتاريخ والإنجاز.
class KhatmaPlan {
  const KhatmaPlan({
    required this.unit,
    required this.startedAtMs,
    this.completedUnits = 0,
  });

  final KhatmaUnit unit;
  final int startedAtMs;
  final int completedUnits;

  int get targetCount => unit.targetCount;

  double get fraction =>
      targetCount == 0 ? 0 : (completedUnits / targetCount).clamp(0.0, 1.0);

  int get remaining => (targetCount - completedUnits).clamp(0, targetCount);

  bool get isComplete => completedUnits >= targetCount;

  KhatmaPlan copyWith({int? completedUnits}) => KhatmaPlan(
        unit: unit,
        startedAtMs: startedAtMs,
        completedUnits: completedUnits ?? this.completedUnits,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'unit': unit.name,
        'startedAtMs': startedAtMs,
        'completedUnits': completedUnits,
      };

  static KhatmaPlan fromJson(Map<String, dynamic> json) => KhatmaPlan(
        unit: KhatmaUnit.values.firstWhere(
          (u) => u.name == json['unit'],
          orElse: () => KhatmaUnit.juz,
        ),
        startedAtMs: (json['startedAtMs'] as num?)?.toInt() ?? 0,
        completedUnits: (json['completedUnits'] as num?)?.toInt() ?? 0,
      );
}

/// حفظ خطة الختمة في التخزين المحلي (FR-30).
class KhatmaPlanStore extends ChangeNotifier {
  KhatmaPlanStore({SharedPreferences? prefs}) : _prefs = prefs;

  static const String prefsKey = 'khatmaPlan';

  SharedPreferences? _prefs;
  KhatmaPlan? _plan;

  KhatmaPlan? get plan => _plan;

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs!.getString(prefsKey);
    if (raw != null && raw.isNotEmpty) {
      _plan = KhatmaPlan.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    }
    notifyListeners();
  }

  /// يبدأ خطة جديدة بالوحدة المختارة.
  Future<void> start(KhatmaUnit unit, {int? startedAtMs}) async {
    _plan = KhatmaPlan(
      unit: unit,
      startedAtMs: startedAtMs ?? DateTime.now().millisecondsSinceEpoch,
    );
    await _save();
  }

  Future<void> addCompletedUnit() async {
    final current = _plan;
    if (current == null || current.isComplete) return;
    _plan = current.copyWith(completedUnits: current.completedUnits + 1);
    await _save();
  }

  /// يضبط الإنجاز على ما حُسب من مواضع الاستماع.
  Future<void> setCompletedUnits(int units) async {
    final current = _plan;
    if (current == null) return;
    _plan = current.copyWith(completedUnits: units);
    await _save();
  }

  Future<void> clear() async {
    _plan = null;
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.remove(prefsKey);
    notifyListeners();
  }

  Future<void> _save() async {
    _prefs ??= await SharedPreferences.getInstance();
    final plan = _plan;
    if (plan == null) return;
    await _prefs!.setString(prefsKey, jsonEncode(plan.toJson()));
    notifyListeners();
  }
}
