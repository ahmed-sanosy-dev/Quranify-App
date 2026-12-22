import 'package:flutter/scheduler.dart';

/// مجسّ زمن الإطارات — بيطبع أسوأ ١٠ إطارات كل ٥ ثواني على logcat.
///
/// ٢١ ديسمبر ٢٠٢٦ — الـANR على المحاكي: خيط main في
/// `FlutterJNI.handlePlatformMessage` (Dart مشغول)، والإطار ٤٩٥٠ms من أول
/// ٥ ثواني تلاوة. قياس تخطيط المقطع طلع ٢ms، فالوقت بيروح فين؟
///
/// `FrameTiming` بيقسّم كل إطار:
///  - `buildDuration`: الـUI thread (بناء + تخطيط + رسم الأوامر).
///  - `rasterDuration`: الـGPU/raster thread.
///  - `totalSpan`: من بداية الإطار لحد ما اتعرض.
///
/// فلو `buildDuration` كبير → المشكلة في الـDart/UI. لو `rasterDuration`
/// كبير → الـGPU. لو الاتنين صغيرين والإطار لسه بطيء → الحاجز حاجة تالتة.
bool _installed = false;

void installFrameTimingsProbe({bool enabled = true}) {
  if (!enabled || _installed) return;
  _installed = true;

  final window = <FrameTiming>[];
  var windowStart = DateTime.now();

  SchedulerBinding.instance.addTimingsCallback((timings) {
    window.addAll(timings);
    final now = DateTime.now();
    final ms = now.difference(windowStart).inMilliseconds;
    if (ms < 5000 || window.isEmpty) return;

    final sorted = [...window]
      ..sort((a, b) => b.totalSpan.inMicroseconds.compareTo(
          a.totalSpan.inMicroseconds));
    final worst = sorted.take(10);
    final worstBuild =
        window.map((t) => t.buildDuration.inMicroseconds).reduce((a, b) => a > b ? a : b);
    final worstRaster = window
        .map((t) => t.rasterDuration.inMicroseconds)
        .reduce((a, b) => a > b ? a : b);

    // ignore: avoid_print
    print('frames_window_ms=$ms frames=${window.length} '
        'worst_build_ms=${(worstBuild / 1000).toStringAsFixed(1)} '
        'worst_raster_ms=${(worstRaster / 1000).toStringAsFixed(1)}');
    for (final t in worst) {
      // ignore: avoid_print
      print('frame build_ms=${(t.buildDuration.inMicroseconds / 1000).toStringAsFixed(1)} '
          'raster_ms=${(t.rasterDuration.inMicroseconds / 1000).toStringAsFixed(1)} '
          'total_ms=${(t.totalSpan.inMicroseconds / 1000).toStringAsFixed(1)}');
    }

    window.clear();
    windowStart = now;
  });
}
