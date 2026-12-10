// ختمة الأيام (إعادة تصميم الختمة): الحساب، إعادة التوزيع، السلسلة، الترحيل.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/khatma_plan.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final start = DateTime(2026, 12, 10);

  KhatmaRun makeRun({int days = 30, Set<int>? pages}) => KhatmaRun(
        id: 'run-1',
        startedAtMs: start.millisecondsSinceEpoch,
        totalDays: days,
        readPages: pages,
      );

  test('٣٠ يومًا = ٢١ صفحة في اليوم، و١٤ يومًا = ٤٤', () {
    expect(makeRun().plannedPagesPerDay, 21);
    expect(makeRun(days: 14).plannedPagesPerDay, 44);
    expect(makeRun(days: 604).plannedPagesPerDay, 1);
  });

  test('ورد اليوم في أول يوم = المتبقي ÷ الأيام الباقية', () {
    final run = makeRun();
    expect(run.dayNumber(start), 1);
    expect(run.daysLeft(start), 30);
    expect(run.todayTarget(start), 21);
  });

  test('لو فاته يوم بيتوزّع المتبقي على الباقي بدل ما يتأخر', () {
    final run = makeRun(pages: <int>{for (var p = 1; p <= 60; p++) p});
    final thirdDay = start.add(const Duration(days: 2));
    expect(run.dayNumber(thirdDay), 3);
    expect(run.daysLeft(thirdDay), 28);
    expect(run.todayTarget(thirdDay), ((604 - 60) / 28).ceil());
    expect(run.todayTarget(thirdDay), 20);
  });

  test('التقدم بيتحسب من الصفحات المقروءة فعلًا', () {
    final run = makeRun();
    expect(run.fraction, 0);
    run.markRead(1, start);
    run.markRead(2, start);
    expect(run.pagesRead, 2);
    expect(run.remainingPages, 602);
    expect(run.nextUnreadPage, 3);
    expect(run.pagesOn(start), 2);
  });

  test('الصفحة ما بتتحسبش مرتين، والتعديل اليدوي بيشيلها', () {
    final run = makeRun();
    expect(run.markRead(5, start), isTrue);
    expect(run.markRead(5, start), isFalse);
    expect(run.pagesRead, 1);
    expect(run.unmarkRead(5, start), isTrue);
    expect(run.pagesRead, 0);
    expect(run.pagesOn(start), 0);
  });

  test('السلسلة بتعد الأيام المتتالية وتقف على أول يوم فاضي', () {
    final run = makeRun();
    final day2 = start.add(const Duration(days: 1));
    final day3 = start.add(const Duration(days: 2));
    run.markRead(1, start);
    run.markRead(2, day2);
    run.markRead(3, day3);
    expect(run.streak(day3), 3);
    final day5 = start.add(const Duration(days: 4));
    expect(run.streak(day5), 0);
  });

  test('الختمة بتخلص لما كل الصفحات تتقرأ', () {
    final run = makeRun(days: 604);
    for (var page = 1; page <= 604; page++) {
      run.markRead(page, start);
    }
    expect(run.isComplete, isTrue);
    expect(run.isFinished, isTrue);
    expect(run.todayTarget(start), 0);
    expect(run.fraction, 1);
  });

  test('الحفظ والتحميل بيرجعوا نفس الصفحات والأيام', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final store = KhatmaRunsStore();
    await store.load();
    await store.start(totalDays: 14, now: start);
    await store.recordPageRead(1, now: start);
    await store.recordPageRead(2, now: start);

    final reloaded = KhatmaRunsStore();
    await reloaded.load();
    final run = reloaded.active!;
    expect(run.totalDays, 14);
    expect(run.pagesRead, 2);
    expect(run.pagesOn(start), 2);
  });

  test('الختمة القديمة بتترحّل بلا ما تتلغي', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      KhatmaPlanStore.prefsKey:
          '{"unit":"juz","startedAtMs":${start.millisecondsSinceEpoch},"completedUnits":3}',
    });
    final store = KhatmaRunsStore();
    await store.load();
    final run = store.active!;
    expect(run.pagesRead, 60, reason: '٣ أجزاء = ٦٠ صفحة تقريبًا');
    expect(run.nextUnreadPage, 61);
  });

  test('إنهاء الختمة بينقلها للسجل', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final store = KhatmaRunsStore();
    await store.load();
    await store.start(totalDays: 30, now: start);
    await store.finish(now: start);
    expect(store.active, isNull);
    expect(store.history.length, 1);
  });
}
