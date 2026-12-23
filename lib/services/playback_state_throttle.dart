/// تقييد تحديثات حالة التشغيل المرسلة للمنصة.
///
/// عيب ٢٣ ديسمبر ٢٠٢٦ (مقاس على المحاكي، APK قياس): أثناء التلاوة
/// `just_audio` بيبعت أحداث تشغيل بمعدل **~٣٠٠٠ في الثانية** على جهاز بطيء
/// (`pbe=193000` في دقيقة). `AudioHandler` كان بيحوّل كل حدث لـ
/// `playbackState.add(...)`، وكل واحدة بتتبعت للمنصة كرسالة قناة وبتعيد بناء
/// الإشعار. النتيجة: الخيط الرئيسي ١٠٤٪ (كور كامل)، والذاكرة بتزيد
/// **١٢ ميجا في الثانية** (١٠٣ → ٦٦٣ ميجا في دقيقة). لما الجهاز يقرب من
/// حدّه، أول لمسة بتستنى ٥ ثواني → `ANR` → «Force finishing» والتطبيق
/// بيرجع لشاشة الهوم.
///
/// القاعدة هنا: التغيير الحقيقي (تشغيل/إيقاف، حالة المعالجة، فهرس الطابور)
/// بيتبعت فورًا. تغيّر الموضع لوحده بيتجمّع لحد [minInterval]. شريط التقدّم
/// في الواجهة مش متأثر: بيقرا من `handlerPositionStream` (٢٠٠ مللي) مش من
/// `playbackState`.
class PlaybackStateThrottle {
  PlaybackStateThrottle({this.minInterval = const Duration(milliseconds: 500)});

  /// أقل مدة بين تحديثين لما مفيش تغيير في الحالة نفسها.
  final Duration minInterval;

  DateTime? _last;
  bool? _playing;
  Object? _processing;
  int? _index;

  /// عدد التحديثات اللي عدت — للاختبار والقياس.
  int pushes = 0;

  /// `true` معناه «ابعت التحديث ده»، و`false` معناه «اتخطّى، هيتجمّع مع اللي بعده».
  bool shouldPush({
    required bool playing,
    required Object? processing,
    required int? index,
    required DateTime now,
  }) {
    final changed = playing != _playing ||
        processing != _processing ||
        index != _index;
    final last = _last;
    if (!changed && last != null && now.difference(last) < minInterval) {
      return false;
    }
    _playing = playing;
    _processing = processing;
    _index = index;
    _last = now;
    pushes++;
    return true;
  }
}
