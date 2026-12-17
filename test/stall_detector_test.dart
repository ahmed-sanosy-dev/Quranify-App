// «التشغيل واقف»: الموضع ثابت والبَفَر مش بيتقدّم.
//
// عيب ١٧ ديسمبر ٢٠٢٦ (قياس على test27): `PLAYING` و`pos=613ms` ثابت ٧٤ ثانية
// و`buf=1853` مش بيزيد — والمستخدم شايف «شغال» وصوت مش جاي. المراقب القديم
// كان بيلغي نفسه أول ما **المدة** تتعرف. الحالات التلاتة اللي اتطلبوا هنا.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/stall_detector.dart';

void main() {
  late DateTime clock;
  late StallDetector detector;

  setUp(() {
    clock = DateTime(2026, 12, 17, 12);
    detector = StallDetector(
      threshold: const Duration(seconds: 15),
      now: () => clock,
    );
  });

  bool tick(Duration position, {Duration buffered = const Duration(seconds: 2)}) {
    return detector.tick(position: position, buffered: buffered, playing: true);
  }

  test('موضع ثابت ٢٠ ثانية ⇒ الحالة ظهرت', () {
    expect(tick(const Duration(milliseconds: 613)), isFalse);
    // ٧ نبضات = ١٤ ثانية: أقل من المهلة (١٥) — لسه مش وقفة.
    for (var i = 0; i < 7; i++) {
      clock = clock.add(const Duration(seconds: 2));
      expect(tick(const Duration(milliseconds: 613)), isFalse,
          reason: 'لسه ${(i + 1) * 2} ثانية — مش وقفة');
    }
    clock = clock.add(const Duration(seconds: 6)); // ٢٠ ثانية
    expect(tick(const Duration(milliseconds: 613)), isTrue);
  });

  test('موضع بيتحرك ⇒ الحالة مظهرتش', () {
    var position = Duration.zero;
    for (var i = 0; i < 20; i++) {
      clock = clock.add(const Duration(seconds: 2));
      position += const Duration(seconds: 2);
      expect(tick(position), isFalse, reason: 'الموضع بيتحرك كل نبضة');
    }
  });

  test('الموضع اتحرك بعد الظهور ⇒ الحالة اختفت', () {
    expect(tick(const Duration(milliseconds: 613)), isFalse);
    clock = clock.add(const Duration(seconds: 20));
    expect(tick(const Duration(milliseconds: 613)), isTrue);

    clock = clock.add(const Duration(seconds: 2));
    expect(tick(const Duration(seconds: 1)), isFalse,
        reason: 'رجع بيتحرك ⇒ الحالة ترجع طبيعي لوحدها');
    expect(detector.stalled, isFalse);
  });

  test('البَفَر بيتقدّم لوحده ⇒ مش وقفة', () {
    expect(tick(const Duration(milliseconds: 613),
            buffered: const Duration(seconds: 2)), isFalse);
    clock = clock.add(const Duration(seconds: 20));
    expect(tick(const Duration(milliseconds: 613),
            buffered: const Duration(seconds: 30)), isFalse,
        reason: 'البَفَر بيتقدّم، فالاتصال شغّال');
  });

  test('الموقوف مش «واقف» — والعدّاد بيبدأ من جديد', () {
    clock = clock.add(const Duration(seconds: 20));
    expect(
      detector.tick(
          position: const Duration(milliseconds: 613),
          buffered: Duration.zero,
          playing: false),
      isFalse,
    );
    clock = clock.add(const Duration(seconds: 2));
    expect(tick(const Duration(milliseconds: 613)), isFalse,
        reason: 'عدّاد جديد من لحظة التشغيل');
  });
}
