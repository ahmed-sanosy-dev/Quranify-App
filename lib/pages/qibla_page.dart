import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/compass.dart';
import 'package:quran_fi/services/magnetic_declination.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/qibla.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// شاشة القبلة: بوصلة من حسّاس الجهاز بلا إنترنت.
///
/// اتجاه الكعبة بيتحسب من إحداثيات المدينة المختارة في مواقيت الصلاة
/// (`PrayerSettings.city`)، فمفيش أي طلب صلاحية موقع ولا شبكة.
class QiblaPage extends StatefulWidget {
  const QiblaPage({super.key, this.readings, this.city, this.now});

  /// للاختبار: تاريخ حساب الانحراف المغناطيسي. بدونه بياخد `DateTime.now()`،
  /// والانحراف بيتغيّر يوم بيوم فالجولدن كان بيتغيّر معاه (٢٨ بكسل في
  /// qibla.png بين يوم ويوم) — جولدن بيقرا الساعة مش جولدن.
  final DateTime? now;

  /// للاختبار: تيار قراءات جاهز. في التطبيق بيتاخد من حسّاسات الجهاز.
  final Stream<CompassReading>? readings;

  /// للاختبار: مدينة بدل المحفوظة في الإعدادات.
  final PrayerCity? city;

  @override
  State<QiblaPage> createState() => _QiblaPageState();
}

class _QiblaPageState extends State<QiblaPage> {
  StreamSubscription<CompassReading>? _sub;
  CompassReading? _reading;
  bool _sensorUnavailable = false;
  Timer? _watchdog;

  PrayerCity get _city {
    if (widget.city != null) return widget.city!;
    if (getIt.isRegistered<PrayerSettings>())
      return getIt<PrayerSettings>().city;
    return PrayerCity.presets.first;
  }

  double get _qiblaBearing => Qibla.bearingToKaaba(
        latitude: _city.latitude,
        longitude: _city.longitude,
      );

  /// R3-٤: الانحراف المغناطيسي عند موقع المدينة (شرق موجب). زاوية الكعبة
  /// محسوبة من الشمال الحقيقي، وقراءة الجهاز من الشمال المغناطيسي، فمن غير
  /// التصحيح الاتجاه بيغلط بحوالي ٤° في مصر (~٧٠ كم على ١٠٠٠ كم).
  double get _declination => MagneticDeclination.at(
        latitude: _city.latitude,
        longitude: _city.longitude,
        date: widget.now,
      );

  /// اتجاه أعلى الجهاز من الشمال الحقيقي (بعد تصحيح الانحراف).
  double _trueHeadingOf(CompassReading reading) =>
      MagneticDeclination.trueHeading(
        magneticHeading: reading.heading,
        declination: _declination,
      );

  /// الانحراف بين اتجاه القبلة واتجاه الجهاز الحقيقي.
  double _deviationOf(CompassReading reading) => Qibla.deviation(
        qiblaBearing: _qiblaBearing,
        deviceHeading: _trueHeadingOf(reading),
      );

  @override
  void initState() {
    super.initState();
    final stream = widget.readings ?? compassReadings();
    _sub = stream.listen(
      (reading) {
        if (!mounted) return;
        setState(() {
          _reading = reading;
          _sensorUnavailable = false;
        });
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _sensorUnavailable = true);
      },
    );
    // لو الحسّاس سكت (جهاز بلا مغناطيسية) ما نفضلش مستنيين للأبد.
    _watchdog = Timer(const Duration(seconds: 3), () {
      if (!mounted || _reading != null) return;
      setState(() => _sensorUnavailable = true);
    });
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  /// «١٢° يمين» / «٦٢° يسار» — اتجاه الانحراف زي أي بوصلة: موجب يمين،
  /// سالب يسار. قبل كده كانت السالبة بتتكتب «شمال» وده غلط (R3-١).
  String get _deviationLabel {
    final reading = _reading;
    if (reading == null) return '—';
    final deviation = _deviationOf(reading);
    // «على القبلة» تتبع نفس هامش isAligned، وإلا ممكن السهم يبقى داخل الهامش
    // والنص يقول «٥° يسار» في نفس اللحظة.
    if (Qibla.isAligned(deviation)) return 'على القبلة';
    final rounded = deviation.round();
    final side = rounded > 0 ? 'يمين' : 'يسار';
    // ١٦ ديسمبر ٢٠٢٦: كان الرقم خام فبيطلع «43° يمين» — نفس عيلة الأرقام
    // الخام في l10n، لكن هنا في الويدجت. «١٢°» في التوثيق فوق كانت عربية
    // والكود بيطلع لاتيني.
    return '${arabicDigits(rounded.abs())}° $side';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reading = _reading;
    final deviation = reading == null ? 0.0 : _deviationOf(reading);
    final trueHeading = reading == null ? 0.0 : _trueHeadingOf(reading);
    final aligned = reading != null && Qibla.isAligned(deviation);
    // R3-٤: قبل أول قراءة مفيش اتجاه أصلًا، فما ينفعش نعرض قرص كامل وسهم
    // عند ٠° وكانه قراءة حقيقية (كان بيحصل أول ٣ ثواني لحد الـwatchdog).
    final waiting = reading == null && !_sensorUnavailable;
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('القبلة')),
      body: ListView(
        // المسافة السفلية = الشريط العائم، عشان آخر سطر ما يتغطاش.
        padding: const EdgeInsets.fromLTRB(
          TarteelTokens.spaceLg,
          TarteelTokens.spaceMd,
          TarteelTokens.spaceLg,
          TarteelTokens.navScrimHeight,
        ),
        children: [
          Text(
            'اتجاه الكعبة من ${_city.nameAr}: '
            '${arabicDigits(_qiblaBearing.round())}° من الشمال',
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 15,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceSm),
          Text(
            'حطّ الجهاز أفقيًا بعيد عن أي حديد أو مغناطيس، ولفّه ببطء لحد ما السهم يطلع فوق.',
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 13,
              height: 1.6,
              color: colors.outline,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceLg),
          if (_sensorUnavailable)
            _MessageCard(
              icon: Icons.sensors_off,
              title: 'حسّاس الاتجاه مش متاح',
              body:
                  'الجهاز ده ما بيديش قراءة بوصلة. استخدم زاوية الكعبة المكتوبة فوق '
                  'مع أي بوصلة، أو جرّب جهازًا تاني.',
            )
          else ...[
            Center(
              child: _CompassDial(
                deviation: deviation,
                aligned: aligned,
                trueHeading: trueHeading,
                hasReading: reading != null,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceLg),
            Center(
              child: Text(
                waiting ? '…' : _deviationLabel,
                style: TextStyle(
                  fontFamily: TarteelTokens.headingFontFamily,
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: aligned ? colors.primary : colors.onSurface,
                ),
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            Center(
              child: Text(
                waiting
                    ? 'بنستنى قراءة حسّاس الاتجاه…'
                    : aligned
                        ? 'أنت في اتجاه القبلة'
                        : 'لف الجهاز في اتجاه السهم',
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 13,
                  color: colors.outline,
                ),
              ),
            ),
            if (waiting)
              const Padding(
                padding: EdgeInsets.only(top: TarteelTokens.spaceSm),
                child: Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            if (reading != null && reading.needsCalibration) ...[
              const SizedBox(height: TarteelTokens.spaceMd),
              _MessageCard(
                icon: Icons.explore_off,
                title: 'الحسّاس محتاج معايرة',
                body:
                    'حرّك الجهاز في الهوا على شكل رقم ٨ كذا مرة، وبعّده عن أي حديد '
                    'أو مغناطيس، وبعدها الاتجاه يظبط.',
              ),
            ],
          ],
          const SizedBox(height: TarteelTokens.spaceLg),
          Text(
            'الحساب: زاوية الدائرة العظمى بين موقعك والكعبة (٢١٫٤٢٢٥ شمالًا، '
            '٣٩٫٨٢٥٢ شرقًا). حسّاس الجهاز بيقيس الشمال المغناطيسي، فبنصحّح '
            'الفرق (الانحراف المغناطيسي في ${_city.nameAr} حوالي '
            '${arabicDigits(_declination.abs().toStringAsFixed(1))}° '
            '${_declination >= 0 ? 'شرق' : 'غرب'}) عشان السهم يشاور على '
            'الشمال الحقيقي.',
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 12,
              height: 1.6,
              color: colors.outline,
            ),
          ),
        ],
      ),
    );
  }
}

/// قرص البوصلة: حلقة درجات بتلف مع اتجاه الجهاز، علامة شمال حقيقية،
/// وسهم القبلة.
///
/// R3-٤ (١١ ديسمبر ٢٠٢٦): قبل كده كان قرص ثابت بلا أي مرجع للشمال، وكلمة
/// «الكعبة» كانت بتلف مع السهم وتقع فوقه. دلوقتي:
///   • الحلقة والدرجات بتلف عكس اتجاه الجهاز، فالشمال الحقيقي في مكانه الصح.
///   • علامة «ش» للشمال بتتحرك مع الحلقة، والنص بيفضل أفقي.
///   • كلمة «الكعبة» قدام طرف السهم (مش فوقه) وبتفضل أفقية.
class _CompassDial extends StatelessWidget {
  const _CompassDial({
    required this.deviation,
    required this.aligned,
    required this.trueHeading,
    required this.hasReading,
  });

  /// من أعلى الجهاز لاتجاه القبلة، بالدرجات (موجب = يمين).
  final double deviation;

  /// اتجاه أعلى الجهاز من الشمال الحقيقي، بالدرجات.
  final double trueHeading;

  final bool aligned;
  final bool hasReading;

  static const double _size = 260;
  static const double _radius = _size / 2;

  /// موضع عنصر على محيط القرص: زاوية ٠ فوق، موجب مع عقارب الساعة.
  Widget _atAngle({
    required double angleDeg,
    required double radius,
    required Widget child,
    double width = 68,
    double height = 22,
  }) {
    final rad = angleDeg * math.pi / 180;
    final cx = _radius + radius * math.sin(rad);
    final cy = _radius - radius * math.cos(rad);
    return Positioned(
      left: cx - width / 2,
      top: cy - height / 2,
      width: width,
      height: height,
      child: Center(child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = aligned ? colors.primary : colors.onSurface;
    return SizedBox(
      width: _size,
      height: _size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // خلفية القرص.
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color.alphaBlend(
                colors.primary.withValues(alpha: 0.08),
                colors.surface,
              ),
              border: Border.all(
                color: colors.outline.withValues(alpha: 0.4),
                width: 2,
              ),
            ),
          ),
          // حلقة الدرجات بتلف عكس اتجاه الجهاز: الشمال بيفضل في مكانه.
          Transform.rotate(
            angle: -trueHeading * math.pi / 180,
            child: CustomPaint(
              size: const Size(_size, _size),
              painter: _DialRingPainter(color: colors.outline),
            ),
          ),
          // علامة الشمال الحقيقي (نص أفقي دايمًا).
          if (hasReading)
            _atAngle(
              angleDeg: -trueHeading,
              radius: _radius - 18,
              child: Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.surface,
                  border: Border.all(color: colors.outline),
                ),
                child: Text(
                  'ش',
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
              ),
            ),
          // سهم القبلة.
          if (hasReading) ...[
            Transform.rotate(
              angle: deviation * math.pi / 180,
              child: CustomPaint(
                size: const Size(_size, _size),
                painter: _NeedlePainter(color: accent),
              ),
            ),
            // «الكعبة» قدام طرف السهم، مش فوقه، وبتبقى أفقية.
            _atAngle(
              angleDeg: deviation,
              radius: _radius - 46,
              child: Text(
                'الكعبة',
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
              ),
            ),
          ],
          // محور القرص.
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

/// دواير وشرطات الدرجات (كل ٣٠° شرطة كبيرة).
class _DialRingPainter extends CustomPainter {
  const _DialRingPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.45)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (var deg = 0; deg < 360; deg += 10) {
      final rad = (deg - 90) * math.pi / 180;
      final major = deg % 30 == 0;
      final outer = radius - 6;
      final inner = outer - (major ? 12 : 6);
      canvas.drawLine(
        center + Offset(math.cos(rad), math.sin(rad)) * inner,
        center + Offset(math.cos(rad), math.sin(rad)) * outer,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DialRingPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// سهم القبلة: رأس من المحور للخارج، وذيل قصير في الناحية التانية.
class _NeedlePainter extends CustomPainter {
  const _NeedlePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final tip = size.width / 2 - 52;
    final paint = Paint()..color = color;
    // الرأس.
    final head = Path()
      ..moveTo(center.dx, center.dy - tip)
      ..lineTo(center.dx - 11, center.dy - tip + 26)
      ..lineTo(center.dx + 11, center.dy - tip + 26)
      ..close();
    canvas.drawPath(head, paint);
    // الجسم.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(center.dx, center.dy - tip / 2 + 10),
            width: 5,
            height: tip - 26),
        const Radius.circular(2.5),
      ),
      paint,
    );
    // الذيل.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(center.dx, center.dy + 22), width: 5, height: 40),
        const Radius.circular(2.5),
      ),
      Paint()..color = color.withValues(alpha: 0.35),
    );
  }

  @override
  bool shouldRepaint(_NeedlePainter oldDelegate) => oldDelegate.color != color;
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(TarteelTokens.spaceMd),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.primary.withValues(alpha: 0.12),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.primary),
          const SizedBox(width: TarteelTokens.spaceSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: TarteelTokens.headingFontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 13,
                    height: 1.6,
                    color: colors.outline,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
