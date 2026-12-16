// إعدادات القراءة: تشغيل آية آية، تمييز الكلمة أثناء التلاوة، شكل علامة
// المتابعة (مواصفات التصميم §١٩٫٦).
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('الافتراضي: تشغيل آية آية وتمييز الكلمة مفعّلين، والعلامة «لون الآية»',
      () async {
    const settings = ReadingSettings();
    expect(await settings.versePlaybackEnabled(), isTrue);
    expect(await settings.wordByWordEnabled(), isTrue);
    expect(await settings.highlightStyle(), VerseHighlightStyle.color);
  });

  test('الإعداد بيتحفظ وبيرجع', () async {
    const settings = ReadingSettings();
    await settings.setVersePlaybackEnabled(false);
    await settings.setWordByWordEnabled(false);
    await settings.setHighlightStyle(VerseHighlightStyle.margin);

    const reread = ReadingSettings();
    expect(await reread.versePlaybackEnabled(), isFalse);
    expect(await reread.wordByWordEnabled(), isFalse);
    expect(await reread.highlightStyle(), VerseHighlightStyle.margin);
  });

  test('التخزين القديم بيرجع لشكل موجود مش لشكل اتشال', () async {
    // `fill` و`underline` كانوا أشكال الإصدار اللي قبل التصميم الجديد.
    SharedPreferences.setMockInitialValues(
        <String, Object>{ReadingSettings.highlightKey: 'fill'});
    expect(await const ReadingSettings().highlightStyle(),
        VerseHighlightStyle.color);

    SharedPreferences.setMockInitialValues(
        <String, Object>{ReadingSettings.highlightKey: 'underline'});
    expect(await const ReadingSettings().highlightStyle(),
        VerseHighlightStyle.color);

    SharedPreferences.setMockInitialValues(
        <String, Object>{ReadingSettings.highlightKey: 'both'});
    expect(await const ReadingSettings().highlightStyle(),
        VerseHighlightStyle.both);
  });

  test('قيمة غريبة في التخزين بترجع للافتراضي', () async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{ReadingSettings.highlightKey: 'something-else'});
    const settings = ReadingSettings();
    expect(await settings.highlightStyle(), VerseHighlightStyle.color);
  });
}
