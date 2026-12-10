// أسماء الله الحسنى: ٩٩ اسمًا بلا تكرار، ولكل اسم معنى، والبحث بيلاقيهم.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/asma_allah.dart';

void main() {
  test('العدد ٩٩ والترقيم متصل', () {
    expect(asmaAllah.length, 99);
    for (var index = 0; index < asmaAllah.length; index++) {
      expect(asmaAllah[index].number, index + 1);
    }
  });

  test('مفيش اسم مكرر، وكل اسم ومعناه مكتوبين', () {
    final names = asmaAllah.map((item) => item.name).toList();
    expect(names.toSet().length, names.length);
    for (final item in asmaAllah) {
      expect(item.name.trim(), isNotEmpty);
      expect(item.meaning.trim(), isNotEmpty);
      // مفيش أرقام لاتينية أو إنجليزي في المحتوى العربي.
      expect(item.name, isNot(contains(RegExp(r'[a-zA-Z]'))));
      expect(item.meaning, isNot(contains(RegExp(r'[a-zA-Z]'))));
    }
  });

  test('الاسم بالرقم، والرقم برة المدى بيرجع null', () {
    expect(asmaByNameNumber(1)?.name, asmaAllah.first.name);
    expect(asmaByNameNumber(99)?.name, asmaAllah.last.name);
    expect(asmaByNameNumber(0), isNull);
    expect(asmaByNameNumber(100), isNull);
  });

  test('البحث في الاسم والمعنى، والفاضي بيرجع الكل', () {
    expect(searchAsma('').length, 99);
    expect(searchAsma('   ').length, 99);
    expect(searchAsma('الرحمن').first.name, 'الرحمن');
    final byMeaning = searchAsma('رحمة');
    expect(byMeaning, isNotEmpty);
    expect(byMeaning.any((item) => item.name == 'الرحيم'), isTrue);
    expect(searchAsma('اسم مش موجود خالص'), isEmpty);
  });
}
