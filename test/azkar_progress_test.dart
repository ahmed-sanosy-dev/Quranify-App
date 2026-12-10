// عداد الأذكار وعلامة «تم»: الحفظ والرجوع بعد إعادة التشغيل.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/azkar_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('العداد يزيد ويُحفظ ويرجع بعد إعادة التحميل', () async {
    final progress = AzkarProgress();
    await progress.increment(1, 0);
    await progress.increment(1, 0);
    await progress.increment(2, 3);

    final reloaded = await AzkarProgress.load();
    expect(reloaded.countOf(1, 0), 2);
    expect(reloaded.countOf(2, 3), 1);
    expect(reloaded.countOf(1, 1), 0);
  });

  test('علامة «تم» تتعلّم وتتلغي وتُحفظ', () async {
    final progress = AzkarProgress();
    await progress.toggleDone(4, 2);
    expect(progress.isDone(4, 2), isTrue);
    expect(progress.doneInSection(4), 1);

    final reloaded = await AzkarProgress.load();
    expect(reloaded.isDone(4, 2), isTrue);

    await reloaded.toggleDone(4, 2);
    final after = await AzkarProgress.load();
    expect(after.isDone(4, 2), isFalse);
    expect(after.doneInSection(4), 0);
  });

  test('ملف تقدّم تالف لا يمنع فتح الشاشة', () async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{AzkarProgress.prefsKey: 'not json'});
    final progress = await AzkarProgress.load();
    expect(progress.counts, isEmpty);
    expect(progress.done, isEmpty);
  });
}
