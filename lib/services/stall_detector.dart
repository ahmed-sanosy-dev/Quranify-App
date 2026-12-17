/// كشف «التشغيل واقف»: الموضع مش بيتحرك والبَفَر مش بيتقدّم.
///
/// عيب (١٧ ديسمبر ٢٠٢٦، قياس على test27): `state=PLAYING` و`pos=613ms` ثابت
/// ٧٤ ثانية و`buf=1853` مش بيزيد — والمستخدم شايف «شغال» وصوت مش جاي.
/// السبب في المراقب القديم (`page_manager.dart`): كان بيلغي نفسه أول ما
/// **المدة** تتعرف، مش أول ما **الموضع** يتحرك.
///
/// الكلاس ده **قرار بس**، من غير مؤقّتات ولا واجهة: بيتغذّى بكل نبضة موضع،
/// وبيقول «واقف» لما يعدّي [threshold] من غير أي تقدّم في الموضع أو البَفَر.
///
/// **مش بيعمل حاجة غير إنه يقول.** مفيش إيقاف تشغيل، ومفيش تغيير حالة: الصوت
/// بيفضل زي ما هو، ولو رجع بيتحرك الحالة ترجع `false` لوحدها.
class StallDetector {
  StallDetector({
    this.threshold = const Duration(seconds: 15),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// قد إيه من غير تقدّم قبل ما نعلن الوقفة.
  final Duration threshold;
  final DateTime Function() _now;

  Duration? _lastPosition;
  Duration? _lastBuffered;
  DateTime? _lastProgressAt;
  bool _stalled = false;

  bool get stalled => _stalled;

  /// نبضة جديدة. ترجّع الحالة بعد التحديث.
  ///
  /// [playing]: لو مش شغّال، الحالة بتترجع `false` والعدّاد بيبدأ من جديد
  /// (الوقفة مش عيب لما يكون موقوف أصلًا).
  bool tick({
    required Duration position,
    required Duration buffered,
    required bool playing,
  }) {
    if (!playing) {
      _lastPosition = null;
      _lastBuffered = null;
      _lastProgressAt = null;
      _stalled = false;
      return false;
    }
    final now = _now();
    final moved = _lastPosition == null ||
        position != _lastPosition ||
        buffered != _lastBuffered;
    if (moved) {
      _lastPosition = position;
      _lastBuffered = buffered;
      _lastProgressAt = now;
      _stalled = false;
      return false;
    }
    final since = _lastProgressAt;
    if (since == null) {
      _lastProgressAt = now;
      return false;
    }
    _stalled = now.difference(since) >= threshold;
    return _stalled;
  }

  void reset() {
    _lastPosition = null;
    _lastBuffered = null;
    _lastProgressAt = null;
    _stalled = false;
  }
}
