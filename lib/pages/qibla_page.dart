import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:quran_fi/services/compass.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/qibla.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// شاشة القبلة: بوصلة من حسّاس الجهاز بلا إنترنت.
///
/// اتجاه الكعبة بيتحسب من إحداثيات المدينة المختارة في مواقيت الصلاة
/// (`PrayerSettings.city`)، فمفيش أي طلب صلاحية موقع ولا شبكة.
class QiblaPage extends StatefulWidget {
  const QiblaPage({super.key, this.readings, this.city});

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
    if (getIt.isRegistered<PrayerSettings>()) return getIt<PrayerSettings>().city;
    return PrayerCity.presets.first;
  }

  double get _qiblaBearing => Qibla.bearingToKaaba(
        latitude: _city.latitude,
        longitude: _city.longitude,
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
    final deviation = Qibla.deviation(
      qiblaBearing: _qiblaBearing,
      deviceHeading: reading.heading,
    );
    final rounded = deviation.round();
    if (rounded == 0) return 'على القبلة';
    final side = rounded > 0 ? 'يمين' : 'يسار';
    return '${rounded.abs()}° $side';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reading = _reading;
    final deviation = reading == null
        ? 0.0
        : Qibla.deviation(
            qiblaBearing: _qiblaBearing,
            deviceHeading: reading.heading,
          );
    final aligned = reading != null && Qibla.isAligned(deviation);
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('القبلة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          TarteelTokens.spaceLg,
          TarteelTokens.spaceMd,
          TarteelTokens.spaceLg,
          TarteelTokens.spaceXl,
        ),
        children: [
          Text(
            'اتجاه الكعبة من ${_city.nameAr}: '
            '${_qiblaBearing.round()}° من الشمال',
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
              body: 'الجهاز ده ما بيديش قراءة بوصلة. استخدم زاوية الكعبة المكتوبة فوق '
                  'مع أي بوصلة، أو جرّب جهازًا تاني.',
            )
          else ...[
            Center(child: _CompassDial(deviation: deviation, aligned: aligned)),
            const SizedBox(height: TarteelTokens.spaceLg),
            Center(
              child: Text(
                _deviationLabel,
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
                aligned ? 'أنت في اتجاه القبلة' : 'لف الجهاز في اتجاه السهم',
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 13,
                  color: colors.outline,
                ),
              ),
            ),
            if (reading != null && reading.needsCalibration) ...[
              const SizedBox(height: TarteelTokens.spaceMd),
              _MessageCard(
                icon: Icons.explore_off,
                title: 'الحسّاس محتاج معايرة',
                body: 'حرّك الجهاز في الهوا على شكل رقم ٨ كذا مرة، وبعّده عن أي حديد '
                    'أو مغناطيس، وبعدها الاتجاه يظبط.',
              ),
            ],
          ],
          const SizedBox(height: TarteelTokens.spaceLg),
          Text(
            'الحساب: زاوية الدائرة العظمى بين موقعك والكعبة (٢١٫٤٢٢٥ شمالًا، '
            '٣٩٫٨٢٥٢ شرقًا). الاتجاه مغناطيسي، فممكن يفرق درجات قليلة عن الشمال '
            'الحقيقي حسب المكان.',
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

class _CompassDial extends StatelessWidget {
  const _CompassDial({required this.deviation, required this.aligned});

  final double deviation;
  final bool aligned;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 260,
      height: 260,
      child: Stack(
        alignment: Alignment.center,
        children: [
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
          // السهم بيلف بزاوية الانحراف، فبيشاور على القبلة بالنسبة للجهاز.
          Transform.rotate(
            angle: deviation * math.pi / 180,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.navigation,
                  size: 120,
                  color: aligned ? colors.primary : colors.onSurface,
                ),
                // الكلمة بتلف عكس السهم عشان تفضل مكتوبة أفقيًا.
                Transform.rotate(
                  angle: -deviation * math.pi / 180,
                  child: Text(
                    'الكعبة',
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 13,
                      color: colors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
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
