import 'dart:async';

import 'package:quran_fi/services/qibla.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// قراءة بوصلة واحدة: الاتجاه بالدرجات، وهل الحسّاس محتاج معايرة.
class CompassReading {
  const CompassReading({required this.heading, required this.needsCalibration});

  /// اتجاه أعلى الجهاز من الشمال المغناطيسي، ٠–٣٦٠.
  final double heading;

  final bool needsCalibration;

  @override
  bool operator ==(Object other) =>
      other is CompassReading &&
      other.heading == heading &&
      other.needsCalibration == needsCalibration;

  @override
  int get hashCode => Object.hash(heading, needsCalibration);

  @override
  String toString() => 'CompassReading($heading, calibrate: $needsCalibration)';
}

/// تيار اتجاه الجهاز من حسّاسي التسارع والمغناطيسية.
///
/// ليه مش حسّاس اتجاه جاهز؟ مفيش حسّاس اتجاه في `sensors_plus`؛ الاتجاه
/// بيتحسب من قراءة المغناطيسية مع تعويض ميل الجهاز من قراءة التسارع
/// (`Qibla.headingFromSensors`). التيار بيتجاهل القراءات اللي مش متسقة
/// (جهاز بيتحرك بسرعة أو قراءة مغناطيسية خارج مدى المجال الأرضي).
///
/// أي خطأ من الحسّاس بيتنقل للمستمع كخطأ في التيار، والشاشة بتعرض رسالة
/// واضحة بدل ما تفضل مستنية.
Stream<CompassReading> compassReadings({
  Duration period = const Duration(milliseconds: 100),
  Duration emitInterval = const Duration(milliseconds: 150),
}) {
  late StreamController<CompassReading> controller;
  StreamSubscription<AccelerometerEvent>? accelSub;
  StreamSubscription<MagnetometerEvent>? magSub;
  AccelerometerEvent? accel;
  MagnetometerEvent? mag;
  DateTime lastEmit = DateTime.fromMillisecondsSinceEpoch(0);

  void emit() {
    final a = accel;
    final m = mag;
    if (a == null || m == null) return;
    final now = DateTime.now();
    if (now.difference(lastEmit) < emitInterval) return;
    final heading = Qibla.headingFromSensors(
      ax: a.x,
      ay: a.y,
      az: a.z,
      mx: m.x,
      my: m.y,
      mz: m.z,
    );
    if (heading == null) return;
    lastEmit = now;
    controller.add(CompassReading(
      heading: heading,
      needsCalibration: Qibla.needsCalibration(mx: m.x, my: m.y, mz: m.z),
    ));
  }

  controller = StreamController<CompassReading>(
    onListen: () {
      try {
        accelSub = accelerometerEventStream(samplingPeriod: period).listen(
          (event) {
            accel = event;
            emit();
          },
          onError: controller.addError,
        );
        magSub = magnetometerEventStream(samplingPeriod: period).listen(
          (event) {
            mag = event;
            emit();
          },
          onError: controller.addError,
        );
      } catch (error) {
        controller.addError(error);
      }
    },
    onCancel: () {
      accelSub?.cancel();
      magSub?.cancel();
      accelSub = null;
      magSub = null;
    },
  );
  return controller.stream;
}
