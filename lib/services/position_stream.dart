import 'dart:async';

import 'package:audio_service/audio_service.dart';

/// عدّاد نبضات مؤقّت الموضع — لقياس «إعادة بناء لكل نبضة» بالرقم.
/// بيطبع في فرع القياس فقط (زي `mushaf_shell_builds`).
int debugPositionTicks = 0;

/// تيار موضع التشغيل مبني على `playbackState` الخاص بالمعالج الممرَّر.
///
/// ليه مش `AudioService.position`؟ لأنه تيار static بيقرا المعالج اللي رجّعه
/// `AudioService.init`، وبعد ما التهيئة بقت مؤجّلة (`a546ca3`) كان بيتسجّل قبل
/// ما المعالج يتحدد فما بيطلعش ولا قيمة، فالشريط يقف على ٠٠:٠٠ (عيب ع١).
/// هنا الموضع بيتحسب من آخر حالة مبثوثة: موضع التحديث + الوقت اللي عدّى × السرعة
/// وقت التشغيل، ويتحدّث كل [period] طول ما المشغّل شغال، وفورًا مع أي تغيّر
/// في الحالة (seek مثلًا).
Stream<Duration> handlerPositionStream(
  AudioHandler handler, {
  Duration period = const Duration(milliseconds: 200),
  DateTime Function() now = DateTime.now,
}) {
  late StreamController<Duration> controller;
  StreamSubscription<PlaybackState>? sub;
  Timer? timer;
  Duration? last;

  Duration current() {
    final state = handler.playbackState.value;
    if (!state.playing ||
        state.processingState == AudioProcessingState.buffering ||
        state.processingState == AudioProcessingState.loading) {
      return state.position;
    }
    final elapsed = now().difference(state.updateTime);
    final scaled = Duration(
        microseconds: (elapsed.inMicroseconds * state.speed).round());
    // D1: التقييد بمدة `MediaItem` اتشال. مدة العنصر مش موثوقة (بتحمل مدة
    // السورة اللي قبلها)، والتقييد بالمدة الحقيقية بقى في PageManager اللي
    // بيعرف مدة `durationStream`.
    return state.updatePosition + (elapsed.isNegative ? Duration.zero : scaled);
  }

  void emit() {
    final position = current();
    if (position != last) {
      last = position;
      controller.add(position);
    }
  }

  // المؤقّت بيشتغل وقت التشغيل بس: مش محتاجينه وهو واقف، ووجوده دائمًا
  // بيخلّي الاختبارات تعلّق على مؤقّت شغال بعد ما الشجرة تتقفل.
  void sync() {
    final playing = handler.playbackState.value.playing;
    if (playing) {
      timer ??= Timer.periodic(period, (_) {
        debugPositionTicks++;
        // ignore: avoid_print
        print('pos_tick=$debugPositionTicks');
        emit();
      });
    } else {
      timer?.cancel();
      timer = null;
    }
    emit();
  }

  controller = StreamController<Duration>.broadcast(
    sync: true,
    onListen: () {
      sync();
      sub = handler.playbackState.listen((_) => sync());
    },
    onCancel: () {
      sub?.cancel();
      timer?.cancel();
    },
  );
  return controller.stream;
}
