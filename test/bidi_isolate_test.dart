// عزل النص اللاتيني: الفاصلة العربية ما تقفزش لأول السطر.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/helper/bidi.dart';

void main() {
  test('المقطع اللاتيني بيتحوّط بـisolate والفاصلة تفضل برة', () {
    const input =
        'نصوص أذكار السبوحة من OpenDua v0.0.4 (opendua.org)، بياناتها';
    final output = isolateLatin(input);

    expect(output, contains('\u2066OpenDua v0.0.4 (opendua.org)\u2069'));
    // الفاصلة العربية لسه بعد المقطع اللاتيني ومش جواه.
    expect(output, contains('\u2069،\u200F'));
    // النص العربي ما اتغيّرش.
    expect(
      output
          .replaceAll('\u2066', '')
          .replaceAll('\u2069', '')
          .replaceAll('\u200F', ''),
      input,
    );
  });

  test('نص عربي خالص ما بيتغيّرش', () {
    const input = 'نص عربي بدون أي حروف لاتينية، وفاصلة عادية.';
    expect(isolateLatin(input), input);
  });

  test('رقم لاتيني لوحده بيتحوّط', () {
    expect(isolateLatin('الإصدار 4.0.1 متاح'), contains('\u20664.0.1\u2069'));
  });
}
