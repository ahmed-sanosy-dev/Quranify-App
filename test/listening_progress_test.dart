// تخزين تقدّم الاستماع (FR-30): الحفظ والتحديث والتجميع والمسح.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/listening_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('الحفظ يخزّن الموضع وآخر آية', () async {
    final store = ListeningProgressStore();
    await store.save(
        surahId: 2, positionMs: 60000, lastAyah: 12, totalMs: 300000);

    final saved = store.forSurah(2)!;
    expect(saved.positionMs, 60000);
    expect(saved.lastAyah, 12);
    expect(saved.fraction, closeTo(0.2, 0.001));
    expect(store.startedCount, 1);
  });

  test('التحديث يستبدل صف السورة نفسه ولا يكرّره', () async {
    final store = ListeningProgressStore();
    await store.save(surahId: 2, positionMs: 1000, totalMs: 10000);
    await store.save(surahId: 2, positionMs: 5000, totalMs: 10000);

    expect(store.startedCount, 1);
    expect(store.forSurah(2)!.positionMs, 5000);
  });

  test('العدّ: كم سورة بدأت وكم خلصت وكم سُمع', () async {
    final store = ListeningProgressStore();
    await store.save(surahId: 1, positionMs: 7000, totalMs: 7000);
    await store.save(surahId: 2, positionMs: 3000, totalMs: 9000);
    await store.save(surahId: 3, positionMs: 1000);

    expect(store.startedCount, 3);
    expect(store.finishedCount, 1, reason: 'السورة ١ وصلت لآخرها');
    expect(store.listenedMs, 10000,
        reason: '٧٠٠٠ + ٣٠٠٠، والسورة ٣ بلا مدة معروفة');
  });

  test('الترتيب بالأحدث أولًا', () async {
    final store = ListeningProgressStore();
    await store.save(surahId: 5, positionMs: 10, updatedAtMs: 1000);
    await store.save(surahId: 6, positionMs: 10, updatedAtMs: 5000);

    expect(store.all.first.surahId, 6);
  });

  test('التقدّم يرجع بعد إعادة التشغيل', () async {
    final store = ListeningProgressStore();
    await store.save(
        surahId: 9, positionMs: 42000, lastAyah: 5, totalMs: 120000);

    final reloaded = ListeningProgressStore();
    await reloaded.load();
    expect(reloaded.forSurah(9)!.positionMs, 42000);
    expect(reloaded.forSurah(9)!.lastAyah, 5);
  });

  test('المسح لسورة واحدة ولكل السور', () async {
    final store = ListeningProgressStore();
    await store.save(surahId: 1, positionMs: 10);
    await store.save(surahId: 2, positionMs: 10);

    await store.clear(1);
    expect(store.startedCount, 1);

    await store.clearAll();
    expect(store.startedCount, 0);
  });
}
