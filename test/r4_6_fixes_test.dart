// عيوب R4-٦: همزات بحث أسماء الله، وترتيب مراجع الآيات، وأرقام المواعيد.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/asma_allah.dart';
import 'package:quran_fi/services/arabic_bidi.dart';

void main() {
  test('بحث أسماء الله بيتجاهل الهمزات والتشكيل', () {
    expect(searchAsma('الرؤوف').map((a) => a.name), contains('الرؤوف'));
    expect(searchAsma('الروف').map((a) => a.name), contains('الرؤوف'),
        reason: '«الروف» بلا همزة لازم تلاقي «الرؤوف»');
    expect(searchAsma('الرحمن').map((a) => a.name), contains('الرحمن'));
    expect(searchAsma('الرحْمٰن').map((a) => a.name), contains('الرحمن'));
    expect(searchAsma('زززز'), isEmpty);
  });

  test('مراجع الآيات بتتعزل اتجاهيًا وقت العرض والنص الأصلي ما بيتغيّرش', () {
    const raw = '﴾ [البقرة: ٢٥٥].';
    final rendered = isolateVerseReferences(raw);
    expect(rendered, contains('\u2067[البقرة: ٢٥٥]\u2069'));
    expect(rendered.replaceAll('\u2067', '').replaceAll('\u2069', ''), raw,
        reason: 'العزل اتجاهي بس: مفيش أي تغيير في الحروف');
    // نص بلا مراجع ما بيتغيّرش.
    const plain = 'سبحان الله وبحمده';
    expect(isolateVerseReferences(plain), plain);
  });
}
