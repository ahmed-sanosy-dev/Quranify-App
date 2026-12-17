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
    // بطاقة السور: **نصّها القديم بالحرف** — الرقم من هنا، والكلام مقفول.
    // لو حد غيّر كلام سطح موجود، السطر ده بيفشل.
    expect(wird.surahsCardLine, 'ورد النهاردة: ٧ صفحة · ٦٥٪');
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

  // الحالة اللي الأب طلبها: صفحة **أول سورة جديدة**، مش صفحة في نص سورة.
  test('اسم السورة لما الورد يبدأ في أول صفحة من سورة جديدة', () async {
    final KhatmaDivisions divisions = await KhatmaDivisions.load();
    // أول صفحة في الكهف — الرقم من الفهرس نفسه، مش مكتوب.
    final KhatmaDivisionStart kahfStart = divisions.pageStarts
        .firstWhere((KhatmaDivisionStart s) => s.surah == 18 && s.index > 1);
    expect(divisions.surahOfPage(kahfStart.index), 18);
    // الصفحة اللي قبلها مش الكهف — يعني ده فعلًا أول صفحة.
    expect(divisions.surahOfPage(kahfStart.index - 1), isNot(18));

    // خطة قارية كل الصفحات اللي قبلها ⇒ `nextUnreadPage` = أول صفحة الكهف.
    final KhatmaRun run = KhatmaRun(
      id: 'run-kahf',
      startedAtMs: now.millisecondsSinceEpoch,
      totalDays: 30,
      readPages: Set<int>.from(
          List<int>.generate(kahfStart.index - 1, (int i) => i + 1)),
    );
    expect(run.nextUnreadPage, kahfStart.index);

    final KhatmaWird wird = KhatmaWird.forRun(
      run: run,
      now: now,
      divisions: divisions,
      surahTitle: (int id) => id == 18 ? 'الكهف' : 'سورة $id',
    )!;
    expect(wird.surahName, 'الكهف');
    expect(wird.line, endsWith('· الكهف'));
  });

  test('اسم السورة في نص سورة — مش أول صفحة بس', () async {
    final KhatmaDivisions divisions = await KhatmaDivisions.load();
    final KhatmaDivisionStart kahfStart = divisions.pageStarts
        .firstWhere((KhatmaDivisionStart s) => s.surah == 18 && s.index > 1);
    final int middlePage = kahfStart.index + 1;
    final KhatmaRun run = KhatmaRun(
      id: 'run-mid',
      startedAtMs: now.millisecondsSinceEpoch,
      totalDays: 30,
      readPages:
          Set<int>.from(List<int>.generate(middlePage - 1, (int i) => i + 1)),
    );
    expect(run.nextUnreadPage, middlePage);
    final KhatmaWird wird = KhatmaWird.forRun(
      run: run,
      now: now,
      divisions: divisions,
      surahTitle: (int id) => id == 18 ? 'الكهف' : 'سورة $id',
    )!;
    expect(wird.surahName, 'الكهف');
  });

  test('جمع الأيام بالعربي صح (١ · ٢ · ٣–١٠ · ١١+)', () {
    expect(KhatmaWird.arabicDays(1), 'يوم واحد');
    expect(KhatmaWird.arabicDays(2), 'يومان');
    expect(KhatmaWird.arabicDays(3), '٣ أيام');
    expect(KhatmaWird.arabicDays(10), '١٠ أيام');
    expect(KhatmaWird.arabicDays(11), '١١ يومًا');
    expect(KhatmaWird.arabicDays(30), '٣٠ يومًا');
    // السطر الكامل للبطاقة.
    final KhatmaRun run = activeRun(now);
    final KhatmaWird wird = KhatmaWird.of(run, now)!;
    expect(wird.cardRemaining, 'متبقي ٢١٠ صفحة · ٣٠ يومًا');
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
