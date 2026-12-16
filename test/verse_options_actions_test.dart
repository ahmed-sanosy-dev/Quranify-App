// إجراءات الآية من البطاقة: نفس اللي كانت بتعمله القائمة القديمة، بس من
// الدوال المشتركة — النسخ بيحط النص في الحافظة، الحفظ بيضيف ويشيل من
// المحفوظات، والدوس بيرجّع الخيار الصح.
//
// الاختبار ده هو نقل تغطية `verse_actions_test` قبل ما القائمة تتشال.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/verse_options_card.dart';
import 'package:quran_fi/pages/verse_actions_sheet.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/verse_favorites.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const verse = QuranVerse(
    surah: 2,
    ayah: 255,
    uthmani: 'ٱللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ ٱلۡحَىُّ ٱلۡقَيُّومُ',
    simple: 'الله لا اله الا هو الحي القيوم',
  );

  testWidgets('نسخ بيحط نص الآية ومرجعها في الحافظة', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => copyVerseToClipboard(context,
                  verse: verse, surahName: 'البقرة'),
              child: const Text('انسخ'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('انسخ'));
    await tester.pumpAndSettle();

    expect(copied, isNotNull);
    expect(copied, contains(verse.uthmani));
    expect(copied, contains('البقرة'));
    expect(copied, contains('٢٥٥'));
    expect(find.text('اتنسخت الآية ٢٥٥'), findsOneWidget);
  });

  testWidgets('حفظ بيضيف للمحفوظات وبيشيلها تاني', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const favorites = VerseFavorites();

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => toggleVerseSaved(context, verse: verse),
              child: const Text('احفظ'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('احفظ'));
    await tester.pumpAndSettle();
    expect(await favorites.contains(2, 255), isTrue);

    await tester.tap(find.text('احفظ'));
    await tester.pumpAndSettle();
    expect(await favorites.contains(2, 255), isFalse);
  });

  testWidgets('كل خيار في البطاقة بيرجّع نفسه', (tester) async {
    for (final entry in <VerseOption, String>{
      VerseOption.play: 'تشغيل الآية',
      VerseOption.tafsir: 'تفسير',
      VerseOption.copy: 'نسخ',
      VerseOption.share: 'مشاركة',
      VerseOption.save: 'حفظ',
    }.entries) {
      VerseOption? picked;
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(
              child: SizedBox(
                width: 358,
                child: VerseOptionsCard(onPick: (option) => picked = option),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text(entry.value));
      expect(picked, entry.key, reason: 'الخيار «${entry.value}»');
    }
  });
}
