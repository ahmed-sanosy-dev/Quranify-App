// اختبارات خطة الختمة (FR-30): الوحدات الثلاث، الحدود، وحساب الإنجاز.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/khatma_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late KhatmaDivisions divisions;

  setUpAll(() async {
    divisions = await KhatmaDivisions.load();
  });

  test('الوحدات الثلاث بأهدافها: ٣٠ جزءًا و٦٠٤ صفحات و٦٢٣٦ آية', () {
    expect(KhatmaUnit.juz.targetCount, 30);
    expect(KhatmaUnit.page.targetCount, 604);
    expect(KhatmaUnit.ayah.targetCount, 6236);
    expect(KhatmaUnit.values.length, 3);
  });

  test('حدود الأجزاء والصفحات مطابقة للمصحف المتعارف عليه', () {
    expect(divisions.juzStarts.length, 30);
    expect(divisions.pageStarts.length, 604);
    expect(divisions.juzStarts.first.surah, 1);
    expect(divisions.juzStarts.first.ayah, 1);
    expect(divisions.juzStarts[1].surah, 2);
    expect(divisions.juzStarts[1].ayah, 142);
    expect(divisions.juzStarts.last.surah, 78);
    expect(divisions.juzStarts.last.ayah, 1);
    expect(divisions.pageStarts.first.surah, 1);
    expect(divisions.pageStarts.last.surah, 112);
    expect(divisions.pageStarts.last.ayah, 1);
  });

  test('الجزء والصفحة لأي آية', () {
    expect(divisions.juzOf(1, 1), 1);
    expect(divisions.juzOf(2, 141), 1);
    expect(divisions.juzOf(2, 142), 2);
    expect(divisions.juzOf(78, 1), 30);
    expect(divisions.pageOf(1, 1), 1);
    expect(divisions.pageOf(112, 1), 604);
  });

  test('الإنجاز بالآيات = مجموع ما وصل إليه المستخدم', () {
    expect(divisions.completedUnits(KhatmaUnit.ayah, {1: 7}), 7);
    expect(divisions.completedUnits(KhatmaUnit.ayah, {1: 7, 2: 3}), 10);
    expect(divisions.completedUnits(KhatmaUnit.ayah, {}), 0);
  });

  test('الإنجاز بالأجزاء عند إتمام الفاتحة والبقرة', () {
    final covered = <int, int>{1: 7, 2: 286};
    expect(divisions.completedUnits(KhatmaUnit.juz, covered), 2);
    expect(
      divisions.completedUnits(KhatmaUnit.page, covered),
      greaterThan(40),
    );
  });

  test('لا إنجاز قبل بدء القراءة، والختمة الكاملة تعطي الهدف كله', () {
    expect(divisions.completedUnits(KhatmaUnit.juz, {}), 0);
    final all = <int, int>{
      for (var s = 1; s <= 114; s++) s: 999,
    };
    expect(divisions.completedUnits(KhatmaUnit.juz, all), 30);
    expect(divisions.completedUnits(KhatmaUnit.page, all), 604);
  });

  test('صيغة العدد مع اسم الوحدة', () {
    expect(KhatmaUnit.juz.countLabel(1), '١ جزء');
    expect(KhatmaUnit.juz.countLabel(2), '٢ جزءان');
    expect(KhatmaUnit.juz.countLabel(3), '٣ أجزاء');
    expect(KhatmaUnit.juz.countLabel(30), '٣٠ جزءًا');
    expect(KhatmaUnit.page.countLabel(604), '٦٠٤ صفحة');
    expect(KhatmaUnit.ayah.countLabel(6236), '٦٢٣٦ آية');
  });

  test('نسبة الإنجاز والخطة تُحفظ وتُقرأ', () {
    const plan = KhatmaPlan(
      unit: KhatmaUnit.juz,
      startedAtMs: 1000,
      completedUnits: 6,
    );
    expect(plan.fraction, closeTo(0.2, 1e-9));
    expect(plan.remaining, 24);
    expect(plan.isComplete, isFalse);
    final restored = KhatmaPlan.fromJson(plan.toJson());
    expect(restored.unit, KhatmaUnit.juz);
    expect(restored.completedUnits, 6);
    expect(restored.startedAtMs, 1000);
  });
}
