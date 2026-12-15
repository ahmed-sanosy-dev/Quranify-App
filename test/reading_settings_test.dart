import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('الافتراضي: تشغيل آية-آية مفعّل والتعليم خلفية', () async {
    const settings = ReadingSettings();
    expect(await settings.versePlaybackEnabled(), isTrue);
    expect(await settings.highlightStyle(), VerseHighlightStyle.fill);
  });

  test('الإعداد بيتحفظ وبيرجع', () async {
    const settings = ReadingSettings();
    await settings.setVersePlaybackEnabled(false);
    await settings.setHighlightStyle(VerseHighlightStyle.underline);

    const reread = ReadingSettings();
    expect(await reread.versePlaybackEnabled(), isFalse);
    expect(await reread.highlightStyle(), VerseHighlightStyle.underline);
  });

  test('قيمة غريبة في التخزين بترجع للافتراضي', () async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{ReadingSettings.highlightKey: 'something-else'});
    const settings = ReadingSettings();
    expect(await settings.highlightStyle(), VerseHighlightStyle.fill);
  });
}
