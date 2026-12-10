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

  // FR-28: عنوان عربي لكل قسم، ترجمة أمينة للمعنى، والاسم الأصلي يبقى للإسناد.
  test('كل قسم له عنوان عربي بلا حروف لاتينية، والاسم الأصلي محفوظ', () async {
    final sections = await const AzkarRepository().load();
    for (final section in sections) {
      expect(section.arabicTitle.trim(), isNotEmpty,
          reason: 'القسم ${section.id} بلا عنوان عربي');
      expect(RegExp(r'[A-Za-z]').hasMatch(section.arabicTitle), isFalse,
          reason: 'القسم ${section.id} فيه حروف لاتينية');
      expect(section.title.trim(), isNotEmpty,
          reason: 'القسم ${section.id} فقد اسمه الأصلي');
      expect(section.displayTitle, section.arabicTitle);
    }
    expect(sections.map((s) => s.arabicTitle).toSet().length, sections.length,
        reason: 'عنوانان متطابقان في قسمين');
  });
}
