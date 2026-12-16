// قرار المراجعة ١٦ ديسمبر ٢٠٢٦: صف الترجمة في الإعدادات بيقول اللغة والمترجم
// («الإنجليزية · …»)، مش الناشر والنسخة. والاختيار بيتقرا من الأصول.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/bundled_translation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('الصف: اللغة · المترجم، من meta.json مش من نص مكتوب', () async {
    final meta = await BundledTranslation().meta();
    final label = translationRowLabel(meta);
    expect(label, 'الإنجليزية · ${meta.publisher}');
    expect(label.startsWith('الإنجليزية · '), isTrue);
    expect(label.contains(meta.version), isFalse,
        reason: 'رقم النسخة مكانه التفاصيل و«عن التطبيق»، مش الصف');
  });

  test('الصف مش بيقول «الناشر» ولا بيعرض كود اللغة الخام', () async {
    final meta = await BundledTranslation().meta();
    final label = translationRowLabel(meta);
    expect(label.startsWith('en'), isFalse,
        reason: 'كود اللغة الخام مكانه البيانات، مش الشاشة');
    expect(label, isNot(contains('الناشر:')));
  });

  test('الاختيار بيجي من الأصول: كل مفتاح في القائمة له meta.json', () async {
    final available = await BundledTranslations().available();
    expect(available, isNotEmpty);
    for (final meta in available) {
      expect(File('assets/translations/${meta.key}/meta.json').existsSync(),
          isTrue);
    }
    expect(available.map((m) => m.key), contains('english_saheeh'));
  });

  test('الشاشة بتستخدم نفس الدالة، ومفيش قيمة صف مكتوبة في الكود', () {
    final settings = File('lib/pages/settings_page.dart').readAsStringSync();
    expect(settings.contains('translationRowLabel(meta)'), isTrue,
        reason: 'صف الترجمة لازم يقرا من الدالة اللي بتقرا من meta.json');
    expect(settings.contains("' · '"), isFalse,
        reason: 'اللصق اليدوي « · » هو اللي كان بيعرض الناشر والنسخة');
  });
}
