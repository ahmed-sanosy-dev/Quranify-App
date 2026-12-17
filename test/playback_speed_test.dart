// سرعة تشغيل التلاوة: الإعداد والقيمة والتخزين.
//
// المدى المتفق عليه ٠٫٧٥× – ١٫٥×. الافتراضي مقفول و١×، عشان اللي ما طلبش
// سرعة يسمع بسرعته الطبيعية.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/playback_speed.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('الافتراضي: مقفول وسرعة طبيعية', () async {
    final settings = PlaybackSpeedSettings();
    await settings.load();

    expect(settings.enabled, isFalse);
    expect(settings.speed, PlaybackSpeed.x1);
    expect(settings.appliedSpeed, 1,
        reason: 'ما ينفعش نغيّر سرعة حد ما طلبهاش');
  });

  test('اختيار سرعة بيفعّلها وبيتطبق فورًا', () async {
    final settings = PlaybackSpeedSettings();
    await settings.load();

    await settings.choose(PlaybackSpeed.x125);

    expect(settings.enabled, isTrue);
    expect(settings.speed, PlaybackSpeed.x125);
    expect(settings.appliedSpeed, 1.25);
  });

  // ١٧ ديسمبر ٢٠٢٦: «١×» كانت بتفعّل الإعداد بسرعة ١ — يعني المستخدم يختار
  // ١× ويبقى الإعداد مفعّل، ومفيش طريقة في الواجهة تقفله (setEnabled مكانش
  // بيتنادى من أي مكان). اختيار ١× بقى إطفاء.
  test('اختيار «١×» بيعني إطفاء، مش تفعيل بسرعة ١', () async {
    final settings = PlaybackSpeedSettings();
    await settings.load();
    await settings.choose(PlaybackSpeed.x15);
    expect(settings.enabled, isTrue);

    await settings.choose(PlaybackSpeed.x1);

    expect(settings.enabled, isFalse,
        reason: '«١×» اختيار «مش عايز تسريع» — لازم يقفل الإعداد');
    expect(settings.speed, PlaybackSpeed.x1);
    expect(settings.appliedSpeed, 1);
    // ومحفوظ: إعادة القراءة من نفس التخزين ترجّع نفس الحالة.
    final PlaybackSpeedSettings reread = PlaybackSpeedSettings();
    await reread.load();
    expect(reread.enabled, isFalse);
  });

  test('إيقاف الإعداد بيرجّع السرعة الطبيعية وبيحفظ الاختيار', () async {
    final settings = PlaybackSpeedSettings();
    await settings.load();
    await settings.choose(PlaybackSpeed.x15);

    await settings.setEnabled(false);

    expect(settings.appliedSpeed, 1);
    expect(settings.speed, PlaybackSpeed.x15,
        reason: 'القيمة تفضل محفوظة عشان ما يختارهاش كل مرة');
  });

  test('السرعة والتفعيل بيفضلوا بعد إعادة التشغيل', () async {
    final settings = PlaybackSpeedSettings();
    await settings.load();
    await settings.choose(PlaybackSpeed.x075);

    final reopened = PlaybackSpeedSettings();
    await reopened.load();

    expect(reopened.enabled, isTrue);
    expect(reopened.speed, PlaybackSpeed.x075);
    expect(reopened.appliedSpeed, 0.75);
  });

  test('قيمة محفوظة غريبة بترجع للافتراضي مش لسرعة عشوائية', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'playbackSpeedEnabled': true,
      'playbackSpeedValue': 3.0,
    });
    final settings = PlaybackSpeedSettings();
    await settings.load();

    expect(settings.speed, PlaybackSpeed.x1);
    expect(settings.appliedSpeed, 1);
  });

  test('fromValue/fromName بيرجعوا الافتراضي لأي مدخل مش معروف', () {
    expect(PlaybackSpeed.fromValue(null), PlaybackSpeed.x1);
    expect(PlaybackSpeed.fromValue(1.25), PlaybackSpeed.x125);
    expect(PlaybackSpeed.fromValue(0.9), PlaybackSpeed.x1);
    expect(PlaybackSpeed.fromName('x15'), PlaybackSpeed.x15);
    expect(PlaybackSpeed.fromName('bogus'), PlaybackSpeed.x1);
    expect(PlaybackSpeed.fromName(null), PlaybackSpeed.x1);
  });

  test('كل سرعة ليها تسمية عربية مختلفة', () {
    final labels = PlaybackSpeed.values.map((speed) => speed.labelAr).toList();
    expect(labels.toSet().length, PlaybackSpeed.values.length);
  });
}
