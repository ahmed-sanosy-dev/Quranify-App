// ت٢ (طلب أحمد، ١٠ ديسمبر ٢٠٢٦): عدّاد الذكر بزيادة ونقصان، وتصفير ذكر واحد،
// وتصفير قسم كامل دفعة واحدة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/services/azkar_progress.dart';
import 'package:quran_fi/services/azkar_repository.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('مخزن تقدّم الأذكار', () {
    test('الإنقاص ما بينزلش تحت صفر', () async {
      final progress = AzkarProgress();
      await progress.increment(1, 0);
      await progress.decrement(1, 0);
      expect(progress.countOf(1, 0), 0);
      await progress.decrement(1, 0);
      expect(progress.countOf(1, 0), 0);
    });

    test('تصفير ذكر واحد يشيل العدّاد وعلامة تم', () async {
      final progress = AzkarProgress();
      await progress.increment(1, 0);
      await progress.increment(1, 0);
      await progress.toggleDone(1, 0);
      await progress.resetZikr(1, 0);
      expect(progress.countOf(1, 0), 0);
      expect(progress.isDone(1, 0), isFalse);
    });

    test('تصفير القسم يمس القسم المطلوب بس', () async {
      final progress = AzkarProgress();
      await progress.increment(1, 0);
      await progress.increment(1, 1);
      await progress.toggleDone(1, 1);
      await progress.increment(11, 0);
      await progress.toggleDone(11, 0);

      await progress.resetSection(1);

      expect(progress.countOf(1, 0), 0);
      expect(progress.countOf(1, 1), 0);
      expect(progress.doneInSection(1), 0);
      // القسم ١١ ما يتأثرش (الفهرس «١:» ما بيطابقش «١١:»).
      expect(progress.countOf(11, 0), 1);
      expect(progress.isDone(11, 0), isTrue);
    });

    test('التصفير بيثبت بعد إعادة التحميل', () async {
      final progress = AzkarProgress();
      await progress.increment(2, 0);
      await progress.resetSection(2);
      final reloaded = await AzkarProgress.load();
      expect(reloaded.countOf(2, 0), 0);
    });
  });

  group('شاشة القسم', () {
    late AzkarSection section;

    setUpAll(() async {
      final sections = await const AzkarRepository().load();
      section = sections.firstWhere(
          (s) => s.items.where((i) => i.arabic.isNotEmpty).length >= 2);
    });

    Widget host(Widget child) => MaterialApp(
          theme: buildTarteelTheme(
            palette: TarteelTokens.dark,
            brightness: Brightness.dark,
          ),
          home: child,
        );

    Future<void> pumpPage(WidgetTester tester) async {
      // نمرّر التقدّم جاهزًا: الشاشة بتقبل ده للاختبار، فما بنستناش التخزين.
      await tester.pumpWidget(
          host(AzkarSectionPage(section: section, progress: AzkarProgress())));
      // التقدّم بيتحمّل من التخزين بشكل غير متزامن؛ بنستنى لحد ما الأزرار تظهر.
      await tester.pump();
    }

    testWidgets('الزيادة والنقصان بيغيّروا العدّاد الظاهر', (tester) async {
      await pumpPage(tester);

      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pump();
      expect(find.text('٢'), findsWidgets);

      await tester.tap(find.byIcon(Icons.remove).first);
      await tester.pump();
      expect(find.text('١'), findsWidgets);

      // العدّاد المحفوظ هو اللي اتغير، مش الواجهة بس.
      final saved = await AzkarProgress.load();
      expect(saved.countOf(section.id, 0), 1);
    });

    testWidgets('تصفير ذكر واحد من الشاشة', (tester) async {
      await pumpPage(tester);
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pump();
      expect(find.text('١'), findsWidgets);

      await tester.tap(find.byTooltip('تصفير هذا الذكر').first);
      await tester.pump();
      final saved = await AzkarProgress.load();
      expect(saved.countOf(section.id, 0), 0);
    });

    testWidgets('تصفير القسم كله بعد تأكيد', (tester) async {
      await pumpPage(tester);
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pump();

      await tester.tap(find.byTooltip('إعادة ضبط القسم'));
      await tester.pumpAndSettle();
      expect(find.text('إعادة ضبط القسم'), findsOneWidget);

      await tester.tap(find.text('إعادة الضبط'));
      await tester.pumpAndSettle();

      final saved = await AzkarProgress.load();
      expect(saved.doneInSection(section.id), 0);
      expect(saved.counts.keys.where((k) => k.startsWith('${section.id}:')),
          isEmpty);
    });
  });
}
