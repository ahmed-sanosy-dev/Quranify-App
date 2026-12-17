import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// سرعات تشغيل التلاوة المعروضة للمستخدم.
///
/// المدى المتفق عليه ٠٫٧٥× – ١٫٥×، والقيم دي هي اللي بتتعرض في الاختيار.
enum PlaybackSpeed {
  x075(0.75, '٠٫٧٥×'),
  x1(1, '١×'),
  x125(1.25, '١٫٢٥×'),
  x15(1.5, '١٫٥×');

  const PlaybackSpeed(this.value, this.labelAr);

  final double value;
  final String labelAr;

  /// الافتراضي: السرعة الطبيعية، عشان المستخدم ما يحسّش بتغيير ما طلبهوش.
  static const PlaybackSpeed initial = PlaybackSpeed.x1;

  /// أقرب سرعة معروضة لقيمة محفوظة. قيمة غريبة أو تالفة ⇒ الافتراضي، مش
  /// استثناء ولا سرعة عشوائية.
  static PlaybackSpeed fromValue(double? value) {
    if (value == null) return initial;
    for (final speed in PlaybackSpeed.values) {
      if ((speed.value - value).abs() < 0.001) return speed;
    }
    return initial;
  }

  static PlaybackSpeed fromName(String? name) {
    for (final speed in PlaybackSpeed.values) {
      if (speed.name == name) return speed;
    }
    return initial;
  }
}

/// إعدادات سرعة التلاوة: تفعيل/إيقاف + القيمة، محفوظة بين الجلسات.
///
/// الفيتشر مقفول افتراضيًا: اللي ما طلبش سرعة يسمع بسرعته الطبيعية. والقيمة
/// المختارة بتفضل محفوظة حتى لو الإعداد اتقفل، عشان ما يختارهاش كل مرة.
///
/// **السرعة دي للتلاوة بس**: مش للأذان ولا أصوات الطبيعة. اللي بيطبّقها لازم
/// يستخدم [appliedSpeed] على مشغّل التلاوة وحده.
class PlaybackSpeedSettings extends ChangeNotifier {
  PlaybackSpeedSettings({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String enabledKey = 'playbackSpeedEnabled';
  static const String speedKey = 'playbackSpeedValue';

  final Future<SharedPreferences> Function() _prefs;

  bool enabled = false;
  PlaybackSpeed speed = PlaybackSpeed.initial;

  /// السرعة اللي تتطبق على مشغّل التلاوة فعلًا: ١ لما الإعداد مقفول.
  double get appliedSpeed => enabled ? speed.value : 1;

  Future<void> load() async {
    final prefs = await _prefs();
    enabled = prefs.getBool(enabledKey) ?? false;
    speed = PlaybackSpeed.fromValue(prefs.getDouble(speedKey));
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    enabled = value;
    notifyListeners();
    await _save();
  }

  /// يغيّر القيمة من غير ما يفعّل الإعداد (للتخزين والاختبارات).
  Future<void> setSpeed(PlaybackSpeed value) async {
    speed = value;
    notifyListeners();
    await _save();
  }

  /// اختيار المستخدم من الواجهة.
  ///
  /// اختيار سرعة غير ١ معناه إنه عايز يسمع بيها ⇒ يتفعّل.
  /// **واختيار «١×» معناه إنه مش عايز تسريع ⇒ إطفاء**، مش «تفعيل بسرعة ١».
  /// من غير التفريق ده، المستخدم اللي اختار ١× بيفضل الإعداد مفعّل ومفيش
  /// طريقة في الواجهة تقفله تاني (`setEnabled(false)` مكانش بيتنادى من
  /// أي مكان في `lib/`).
  Future<void> choose(PlaybackSpeed value) async {
    speed = value;
    enabled = value.value != 1.0;
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    final prefs = await _prefs();
    await prefs.setBool(enabledKey, enabled);
    await prefs.setDouble(speedKey, speed.value);
  }
}

/// اللي بيقبل سرعة تشغيل: مشغّل التلاوة وحده.
///
/// مشغّل صوت الطبيعة ومورد صوت الأذان مش من النوع ده، فمفيش طريق للسرعة
/// توصلهم بالغلط.
abstract interface class RecitationSpeedSink {
  Future<void> setSpeed(double speed);
}

/// يربط إعدادات السرعة بمشغّل التلاوة.
///
/// مصدر واحد للتطبيق: عند فتح التطبيق، وعند أي تغيير من الواجهة، بنطبّق
/// [PlaybackSpeedSettings.appliedSpeed] على المشغّل. من غير الربط ده الإعداد
/// بيتحفظ ويتعرض ومفيش أي أثر على الصوت.
class PlaybackSpeedBinding {
  PlaybackSpeedBinding({required this.settings, required this.sink});

  final PlaybackSpeedSettings settings;

  /// `null` على منصة بدون مشغّل تلاوة (الويب) — الربط بيبقى بلا أثر.
  final RecitationSpeedSink? sink;

  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    settings.addListener(_apply);
    unawaited(_apply());
  }

  Future<void> _apply() async {
    final target = sink;
    if (target == null) return;
    try {
      await target.setSpeed(settings.appliedSpeed);
    } catch (_) {
      // فشل تغيير السرعة ما يكسرش التشغيل؛ القيمة المحفوظة تفضل زي ما هي.
    }
  }

  void dispose() {
    settings.removeListener(_apply);
    _started = false;
  }
}

/// يحمّل السرعة المحفوظة ويربطها بمشغّل التلاوة (بداية التطبيق).
Future<PlaybackSpeedBinding> initPlaybackSpeed({
  required PlaybackSpeedSettings settings,
  required RecitationSpeedSink? sink,
}) async {
  await settings.load();
  final binding = PlaybackSpeedBinding(settings: settings, sink: sink);
  binding.start();
  return binding;
}
