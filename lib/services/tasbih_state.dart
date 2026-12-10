// ignore_for_file: deprecated_member_use
import 'package:flutter/foundation.dart';
import 'package:quran_fi/services/shared_prefs.dart';

/// حالة السبحة الرقمية (FR-29).
///
/// عدّاد مستقل عن أي نص ديني: الشاشة تعدّ فقط، ونص الذكر يُضاف بقرار من أحمد
/// مع مصدره. العدّاد يُحفظ محليًا ويرجع بعد إعادة التشغيل، ولكل هدف دورة
/// كاملة تبدأ من جديد بعد الوصول إليه.
class TasbihState extends ChangeNotifier {
  TasbihState({this.target = 33});

  /// الأهداف المعروضة: ٣٣ و٩٩ وبلا حد.
  static const List<int> targets = <int>[33, 99, 0];

  int target;
  int count = 0;
  int cycles = 0;

  /// الذكر المختار من قائمة الأذكار الأربعة.
  int dhikrIndex = 0;

  bool get isComplete => target > 0 && count >= target;

  /// النسبة 0..1 للهدف، أو null حين لا حد.
  double? get fraction => target > 0 ? (count / target).clamp(0.0, 1.0) : null;

  Future<void> load() async {
    final saved = await SharedPrefs.getTasbih();
    if (saved != null) {
      target = saved.target;
      count = saved.count;
      cycles = saved.cycles;
      dhikrIndex = saved.dhikrIndex;
      notifyListeners();
    }
  }

  /// زيادة واحدة. الوصول للهدف يُغلق دورة ويبدأ عدًّا جديدًا.
  Future<void> increment() async {
    if (isComplete) {
      // اللمسة بعد إكمال الهدف تبدأ دورة جديدة من واحد.
      count = 1;
    } else {
      count++;
      if (isComplete) cycles++;
    }
    notifyListeners();
    await _save();
  }

  /// تصفير العدّاد مع الحفاظ على عدد الدورات.
  Future<void> reset() async {
    count = 0;
    notifyListeners();
    await _save();
  }

  /// تغيير الهدف يبدأ من صفر حتى لا تختلط الدورات.
  Future<void> setTarget(int newTarget) async {
    target = newTarget;
    count = 0;
    notifyListeners();
    await _save();
  }

  Future<void> _save() => SharedPrefs.setTasbih(
        count: count,
        target: target,
        cycles: cycles,
        dhikrIndex: dhikrIndex,
      );

  /// اختيار ذكر آخر يبدأ العدّ من صفر حتى لا تختلط الدورات.
  Future<void> setDhikr(int index) async {
    if (index == dhikrIndex) return;
    dhikrIndex = index;
    count = 0;
    notifyListeners();
    await _save();
  }

  /// تصفير كل شيء (العدّاد والدورات).
  Future<void> resetAll() async {
    count = 0;
    cycles = 0;
    notifyListeners();
    await _save();
  }
}
