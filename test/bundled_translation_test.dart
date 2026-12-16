// الترجمة المضمّنة: النص زي ما الناشر أصدره، والعلامة رقم بين قوسين وبس.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/bundled_translation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late BundledTranslation translation;

  setUpAll(() {
    translation = BundledTranslation(
      bundle: _FileBundle(),
    );
  });

  test('الميتا: نور الدولية والنسخة من الملف مش من كود', () async {
    final meta = await translation.meta();
    expect(meta.publisher, 'Noor International Center');
    expect(meta.isRtl, isFalse);
    expect(meta.surahs, 114);
    expect(meta.ayat, 6236);
  });

  test('النص ما اتعدّلش: العلامة جوه النص والحاشية في حقلها', () async {
    final verse = await translation.verse(1, 1);
    expect(verse, isNotNull);
    expect(verse!.text, contains('[2]'));
    expect(verse.footnotes, contains('[2]'));
    expect(verse.markerNumbers, containsAll(<int>[2, 3]));
  });

  test('التوضيحات بين الأقواس مش علامات', () async {
    // ٢:٤ فيها [O Muḥammad] — قوس فيه حروف، جزء من النص.
    final verse = await translation.verse(2, 4);
    expect(verse!.text, contains('['));
    expect(verse.text, contains('O Muḥammad'));
    // مفيش أرقام في الأقواس هنا، فقائمة العلامات فاضية.
    expect(verse.markerNumbers, isEmpty);
    expect(TranslatedVerse.isMarker('O Muḥammad'), isFalse);
    expect(TranslatedVerse.isMarker('12'), isTrue);
  });

  test('النسخة في التطبيق مفيش نسخة مكتوبة في الكود', () {
    // لو حد كتب «1.1.2» في lib، الإسناد هيقول رقم قديم بعد أول تحديث.
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final text = entity.readAsStringSync();
      if (RegExp(r'\b1\.1\.2\b').hasMatch(text)) offenders.add(entity.path);
    }
    expect(offenders, isEmpty,
        reason: 'رقم النسخة بيتقرا من meta.json مش من نص مكتوب');
  });

  test('قائمة الترجمات بتيجي من الأصول: واحدة بس، ومفيش ترجمة مش موجودة',
      () async {
    final available =
        await BundledTranslations().available();
    expect(available, hasLength(1));
    expect(available.single.key, 'english_saheeh');
    expect(available.single.language, 'en');
  });

  test('اسم اللغة للعرض بالعربي', () {
    expect(translationLanguageAr('en'), 'الإنجليزية');
    expect(translationLanguageAr('fr'), 'الفرنسية');
  });
}

/// أصل محلي بدل `rootBundle` في الاختبارات.
class _FileBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final bytes = File(key).readAsBytesSync();
    return ByteData.view(bytes.buffer);
  }
}
