// R2 (١١ ديسمبر ٢٠٢٦): «٢ صفحتان» غلط، و٩٩٩ يوم كان بيتقص لـ٦٠٤ في السكات.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/khatma_page.dart';

void main() {
  test('صيغة عدد الصفحات عربية صح', () {
    expect(pagesLabelForTest(1), 'صفحة واحدة');
    expect(pagesLabelForTest(2), 'صفحتان');
    expect(pagesLabelForTest(3), '٣ صفحات');
    expect(pagesLabelForTest(11), '١١ صفحة');
  });
}
