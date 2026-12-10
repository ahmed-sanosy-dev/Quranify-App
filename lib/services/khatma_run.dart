import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:quran_fi/services/khatma_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ختمة واحدة بخطة أيام: كم صفحة في اليوم، وكم صفحة اتقرأت فعلًا.
///
/// مخطط أحمد المكتوب في `docs/plan-v1.0.4.md`: المدة تحدد ورد اليوم (٦٠٤ ÷
/// الأيام)، والتقدم بيتحسب من الصفحات اللي فتحها في المصحف لا من ضغط «تم»،
/// ولو فاته يوم بيتوزّع المتبقي على الأيام الباقية. الحساب هنا نقي ومختبَر
/// بـ[now] صريح، والحفظ في [KhatmaRunsStore].
class KhatmaRun {
  KhatmaRun({
    required this.id,
    required this.startedAtMs,
    required this.totalDays,
    Set<int>? readPages,
    Map<String, int>? dailyPages,
    this.finishedAtMs,
  })  : readPages = readPages ?? <int>{},
        dailyPages = dailyPages ?? <String, int>{};

  /// عدد صفحات المصحف الكامل.
  static const int totalPages = 604;

  final String id;
  final int startedAtMs;
  final int totalDays;
  final Set<int> readPages;

  /// عدد الصفحات المقروءة في كل يوم، بمفتاح `yyyy-mm-dd`.
  final Map<String, int> dailyPages;

  int? finishedAtMs;

  static String dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  DateTime get startDate {
    final start = DateTime.fromMillisecondsSinceEpoch(startedAtMs);
    return DateTime(start.year, start.month, start.day);
  }

  int get pagesRead => readPages.length;

  int get remainingPages => (totalPages - pagesRead).clamp(0, totalPages);

  double get fraction => (pagesRead / totalPages).clamp(0.0, 1.0);

  bool get isComplete => pagesRead >= totalPages;

  bool get isFinished => finishedAtMs != null || isComplete;

  /// اليوم رقم كم من الختمة (١ في يوم البداية).
  int dayNumber(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(startDate).inDays;
    return diff + 1;
  }

  int get plannedPagesPerDay => (totalPages / totalDays).ceil();

  /// الأيام الباقية بما فيها النهاردة (لا تقل عن يوم).
  int daysLeft(DateTime now) {
    final used = dayNumber(now) - 1;
    return math.max(1, totalDays - used);
  }

  /// ورد النهاردة: المتبقي موزّعًا على الأيام الباقية، فلو فاته يوم يزيد
  /// ورد الأيام اللي بعده بدل ما يفضل متأخر.
  int todayTarget(DateTime now) {
    if (isFinished) return 0;
    final left = daysLeft(now);
    if (left <= 0) return remainingPages;
    return (remainingPages / left).ceil();
  }

  int pagesOn(DateTime date) => dailyPages[dayKey(date)] ?? 0;

  /// سلسلة الأيام المتتالية اللي فيها قراءة، منتهية بالنهاردة أو إمبارح.
  int streak(DateTime now) {
    var count = 0;
    var cursor = DateTime(now.year, now.month, now.day);
    if (pagesOn(cursor) == 0) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (pagesOn(cursor) > 0) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  /// أول صفحة لسه ما اتقرأتش، لزر «اقرأ».
  int get nextUnreadPage {
    for (var page = 1; page <= totalPages; page++) {
      if (!readPages.contains(page)) return page;
    }
    return totalPages;
  }

  /// يسجّل صفحة كمقروءة اليوم. يرجع false لو الصفحة مسجّلة قبل كده.
  bool markRead(int page, DateTime now) {
    if (page < 1 || page > totalPages) return false;
    if (!readPages.add(page)) return false;
    final key = dayKey(now);
    dailyPages[key] = (dailyPages[key] ?? 0) + 1;
    if (isComplete && finishedAtMs == null) {
      finishedAtMs = now.millisecondsSinceEpoch;
    }
    return true;
  }

  /// تعديل يدوي: يشيل الصفحة من المقروء (وتنقص من عدد صفحات اليوم).
  bool unmarkRead(int page, DateTime now) {
    if (!readPages.remove(page)) return false;
    final key = dayKey(now);
    final count = dailyPages[key] ?? 0;
    if (count > 0) dailyPages[key] = count - 1;
    return true;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'startedAtMs': startedAtMs,
        'totalDays': totalDays,
        'readPages': readPages.toList()..sort(),
        'dailyPages': dailyPages,
        'finishedAtMs': finishedAtMs,
      };

  static KhatmaRun fromJson(Map<String, dynamic> json) => KhatmaRun(
        id: (json['id'] as String?) ?? 'khatma',
        startedAtMs: (json['startedAtMs'] as num?)?.toInt() ?? 0,
        totalDays: math.max(1, (json['totalDays'] as num?)?.toInt() ?? 30),
        readPages: <int>{
          for (final page in (json['readPages'] as List<dynamic>? ?? const []))
            (page as num).toInt(),
        },
        dailyPages: <String, int>{
          for (final entry
              in (json['dailyPages'] as Map<String, dynamic>? ?? const {})
                  .entries)
            entry.key: (entry.value as num).toInt(),
        },
        finishedAtMs: (json['finishedAtMs'] as num?)?.toInt(),
      );
}

/// ختمة نشطة + سجل الختمات المنتهية، محفوظة محليًا (FR-30).
class KhatmaRunsStore extends ChangeNotifier {
  KhatmaRunsStore({SharedPreferences? prefs}) : _prefs = prefs;

  static const String runsKey = 'khatmaRuns';
  static const String activeKey = 'khatmaActiveId';

  /// مدة الختمات الجاهزة بالأيام.
  static const List<int> presetDays = <int>[30, 14, 7];

  SharedPreferences? _prefs;
  final List<KhatmaRun> _runs = <KhatmaRun>[];
  String? _activeId;
  bool _loaded = false;

  List<KhatmaRun> get runs => List<KhatmaRun>.unmodifiable(_runs);

  List<KhatmaRun> get history =>
      _runs.where((run) => run.isFinished).toList(growable: false);

  KhatmaRun? get active {
    for (final run in _runs) {
      if (run.id == _activeId && !run.isFinished) return run;
    }
    return null;
  }

  Future<void> load() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = _prefs!.getStringList(runsKey) ?? const <String>[];
    _runs
      ..clear()
      ..addAll(raw.map((entry) {
        try {
          return KhatmaRun.fromJson(jsonDecode(entry) as Map<String, dynamic>);
        } catch (_) {
          return null;
        }
      }).whereType<KhatmaRun>());
    _activeId = _prefs!.getString(activeKey);
    if (_runs.isEmpty) await _migrateLegacyPlan();
    _loaded = true;
    notifyListeners();
  }

  /// ترحيل الخطة القديمة (وحدة + وحدات مكتملة) إلى ختمة أيام، بلا ما نمسح
  /// الخطة القديمة من مكانها.
  Future<void> _migrateLegacyPlan() async {
    final legacyRaw = _prefs!.getString(KhatmaPlanStore.prefsKey);
    if (legacyRaw == null || legacyRaw.isEmpty) return;
    final KhatmaPlan plan;
    try {
      plan = KhatmaPlan.fromJson(jsonDecode(legacyRaw) as Map<String, dynamic>);
    } catch (_) {
      return;
    }
    final pages = switch (plan.unit) {
      KhatmaUnit.page => plan.completedUnits,
      KhatmaUnit.juz => plan.completedUnits * 20,
      KhatmaUnit.ayah =>
        (plan.completedUnits / KhatmaUnit.ayah.targetCount * KhatmaRun.totalPages)
            .round(),
    };
    final startedAt = plan.startedAtMs > 0
        ? plan.startedAtMs
        : DateTime.now().millisecondsSinceEpoch;
    final run = KhatmaRun(
      id: 'legacy-${startedAt}',
      startedAtMs: startedAt,
      totalDays: 30,
      readPages: <int>{for (var page = 1; page <= pages; page++) page},
    );
    if (run.isComplete) run.finishedAtMs = startedAt;
    _runs.add(run);
    if (!run.isComplete) _activeId = run.id;
    await _save();
  }

  Future<KhatmaRun> start({required int totalDays, DateTime? now}) async {
    final started = now ?? DateTime.now();
    final run = KhatmaRun(
      id: 'run-${started.millisecondsSinceEpoch}',
      startedAtMs: started.millisecondsSinceEpoch,
      totalDays: math.max(1, totalDays),
    );
    _runs.add(run);
    _activeId = run.id;
    await _save();
    return run;
  }

  /// يسجّل صفحة اتقرأت في الختمة النشطة (بعد بقائها ٥ ثوانٍ في المصحف).
  Future<bool> recordPageRead(int page, {DateTime? now}) async {
    if (!_loaded) await load();
    final run = active;
    if (run == null) return false;
    final changed = run.markRead(page, now ?? DateTime.now());
    if (changed) await _save();
    return changed;
  }

  Future<void> unmarkPage(int page, {DateTime? now}) async {
    final run = active;
    if (run == null) return;
    if (run.unmarkRead(page, now ?? DateTime.now())) await _save();
  }

  Future<void> finish({DateTime? now}) async {
    final run = active;
    if (run == null) return;
    run.finishedAtMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    _activeId = null;
    await _save();
  }

  Future<void> _save() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setStringList(
      runsKey,
      _runs.map((run) => jsonEncode(run.toJson())).toList(),
    );
    if (_activeId == null) {
      await _prefs!.remove(activeKey);
    } else {
      await _prefs!.setString(activeKey, _activeId!);
    }
    notifyListeners();
  }
}
