// أذكار FR-28: الملف منسوخ حرفيًا من المصدر، والأعداد تطابق ما هو مسجّل.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/azkar_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('الملف فيه ١٣٤ قسمًا و٢٩٣ ذكرًا كما هو مسجّل في الـPRD', () async {
    final sections = await const AzkarRepository().load();
    expect(sections.length, 134);
    expect(sections.fold<int>(0, (sum, s) => sum + s.items.length), 293);
  });

  // المصدر نفسه فيه بنود إرشادية بلا نص عربي (٤٩ بندًا)، ولا نكتب نصًا من عندنا.
  test('كل بند له ترجمة، و٢٤٤ بندًا منها بنص عربي', () async {
    final sections = await const AzkarRepository().load();
    final items = sections.expand((s) => s.items).toList();
    expect(items.where((i) => i.translation.trim().isEmpty), isEmpty);
    expect(items.where((i) => i.arabic.trim().isNotEmpty).length, 244);
    expect(items.where((i) => i.arabic.trim().isEmpty).length, 49);
    expect(sections.first.title, isNotEmpty);
  });
}
