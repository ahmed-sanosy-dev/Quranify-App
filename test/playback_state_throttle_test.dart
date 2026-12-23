import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/playback_state_throttle.dart';

void main() {
  // عيب ٢٣ ديسمبر ٢٠٢٦: المشغّل بيبعت ~٣٠٠٠ حدث في الثانية، وكل حدث كان
  // بيتبعت كتحديث حالة للمنصة → الخيط الرئيسي ١٠٤٪ والذاكرة +١٢ ميجا/ث
  // → ANR على أول لمسة. الاختبارات دي بتثبّت التقييد.
  test('الأحداث المتكررة بنفس الحالة بتتجمّع', () {
    final throttle = PlaybackStateThrottle();
    final start = DateTime(2026, 12, 23, 21, 0, 0);
    var pushed = 0;
    for (var i = 0; i < 1000; i++) {
      if (throttle.shouldPush(
        playing: true,
        processing: 'ready',
        index: 0,
        now: start.add(Duration(milliseconds: i)),
      )) {
        pushed++;
      }
    }
    // ألف حدث في ثانية واحدة: بيعدي اتنين بس — الأول، وواحد لما نافذة
    // النص ثانية تخلص. الباقي كله بيتجمّع (بدل ١٠٠٠ رسالة للمنصة).
    expect(pushed, 2);
    expect(throttle.pushes, 2);
  });

  test('تغيّر الحالة بيتبعت فورًا حتى لو جوه النافذة', () {
    final throttle = PlaybackStateThrottle();
    final t0 = DateTime(2026, 12, 23, 21, 0, 0);
    expect(
        throttle.shouldPush(
            playing: true, processing: 'ready', index: 0, now: t0),
        isTrue);
    expect(
        throttle.shouldPush(
            playing: true,
            processing: 'ready',
            index: 0,
            now: t0.add(const Duration(milliseconds: 50))),
        isFalse);
    // إيقاف مفاجئ: لازم يوصل للمنصة في نفس اللحظة (الإشعار لازم يتغير).
    expect(
        throttle.shouldPush(
            playing: false,
            processing: 'ready',
            index: 0,
            now: t0.add(const Duration(milliseconds: 60))),
        isTrue);
    // تغيّر الآية كمان تغيير حقيقي.
    expect(
        throttle.shouldPush(
            playing: false,
            processing: 'ready',
            index: 1,
            now: t0.add(const Duration(milliseconds: 70))),
        isTrue);
  });

  test('الموضع لوحده بيمر بعد النافذة (نص ثانية)', () {
    final throttle = PlaybackStateThrottle();
    final t0 = DateTime(2026, 12, 23, 21, 0, 0);
    expect(
        throttle.shouldPush(
            playing: true, processing: 'ready', index: 0, now: t0),
        isTrue);
    expect(
        throttle.shouldPush(
            playing: true,
            processing: 'ready',
            index: 0,
            now: t0.add(const Duration(milliseconds: 499))),
        isFalse);
    expect(
        throttle.shouldPush(
            playing: true,
            processing: 'ready',
            index: 0,
            now: t0.add(const Duration(milliseconds: 500))),
        isTrue);
  });
}
