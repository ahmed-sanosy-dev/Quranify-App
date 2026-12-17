// ١٧ ديسمبر ٢٠٢٦ — ورد اليوم: رقم واحد وكلام واحد.
//
// الفريم فيه سطر «ورد اليوم ٧ صفحات · الكهف» تحت التحية، وبطاقة «الختمة» في
// شاشة السور فيها نفس الرقم بنسبة. الاختبارات دي بتثبّت إن:
//   • مفيش خطة = مفيش سطر (مش «٠ صفحة»).
//   • الرقم جاي من `KhatmaRun` نفسه مش مكتوب.
//   • السطرين بيقولوا نفس الكلام.
//   • `surahOfPage` بترجع سورة الصفحة من فهرس تنزيل الحقيقي (٦٠٤ صفحة).
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/khatma_plan.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/services/khatma_wird.dart';

/// خطة شغالة: ٣٠ يوم، ٣٩٤ صفحة مقروءة ⇒ الباقي ٢١٠ على ٣٠ يوم = **٧ صفحات**
/// النهاردة. الرقم بيتحسب، مش مكتوب في الاختبار.
KhatmaRun activeRun(DateTime now) => KhatmaRun(
      id: 'run-1',
      startedAtMs: now.millisecondsSinceEpoch,
      totalDays: 30,
      readPages: Set<int>.from(List<int>.generate(394, (int i) => i + 1)),
    );

void main() {
  // عشان `rootBundle` يقرا `assets/quran/divisions.json` في الاختبار.
  TestWidgetsFlutterBinding.ensureInitialized();
  final DateTime now = DateTime(2026, 12, 17);

  test('مفيش خطة ⇒ مفيش سطر', () {
    expect(KhatmaWird.of(null, now), isNull);
  });

  test('ختمة خلصت ⇒ مفيش سطر (مش «٠ صفحة»)', () {
    final KhatmaRun done = KhatmaRun(
      id: 'run-2',
      startedAtMs: now.millisecondsSinceEpoch,
      totalDays: 30,
      finishedAtMs: now.millisecondsSinceEpoch,
    );
    expect(done.todayTarget(now), 0);
    expect(KhatmaWird.of(done, now), isNull);
  });

  test('الرقم من الخطة: ٧ صفحات، ٦٥٪، والسطر زي الفريم', () {
    final KhatmaRun run = activeRun(now);
    expect(run.todayTarget(now), 7);
    final KhatmaWird wird = KhatmaWird.of(run, now, surahName: 'الكهف')!;
    expect(wird.pages, 7);
    expect(wird.percent, 65);
    expect(wird.line, 'ورد اليوم ٧ صفحات · الكهف');
    // بطاقة السور: نفس الكلام بالحرف + النسبة.
    expect(wird.withPercent, startsWith(wird.line));
    expect(wird.withPercent, 'ورد اليوم ٧ صفحات · الكهف · ٦٥٪');
  });

  test('من غير اسم سورة السطر بيفضل صح', () {
    final KhatmaWird wird = KhatmaWird.of(activeRun(now), now)!;
    expect(wird.line, 'ورد اليوم ٧ صفحات');
  });

  test('صفحة واحدة = «صفحة» مش «صفحات»', () {
    final KhatmaRun run = KhatmaRun(
      id: 'run-3',
      startedAtMs: now.millisecondsSinceEpoch,
      totalDays: 604,
      readPages: Set<int>.from(List<int>.generate(603, (int i) => i + 1)),
    );
    expect(run.todayTarget(now), 1);
    expect(KhatmaWird.of(run, now)!.line, 'ورد اليوم ١ صفحة');
  });

  test('surahOfPage من فهرس تنزيل الحقيقي (٦٠٤ صفحة)', () async {
    final KhatmaDivisions divisions = await KhatmaDivisions.load();
    expect(divisions.pageStarts.length, 604);
    // أول صفحة = الفاتحة. آخر صفحة **بتبدأ** بالإخلاص (١١٢) وفيها الفلق
    // والناس كمان — الدالة بترجع السورة اللي الصفحة بتبدأ بيها، وده اللي
    // سطر «ورد اليوم» بيحتاجه: السورة اللي هتقراها أول حاجة.
    expect(divisions.surahOfPage(1), 1);
    expect(divisions.surahOfPage(604), 112);
    // كل صفحة بترجع السورة اللي الفهرس بيقولها لبدايتها.
    for (final KhatmaDivisionStart start in divisions.pageStarts) {
      expect(divisions.surahOfPage(start.index), start.surah);
    }
    // وبتزيد أو تفضل زي ما هي مع تقدم الصفحات — مش بترجع لورا.
    var previous = 0;
    for (var page = 1; page <= 604; page++) {
      final int surah = divisions.surahOfPage(page);
      expect(surah, greaterThanOrEqualTo(previous));
      previous = surah;
    }
  });
}
