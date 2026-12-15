// مشاركة الآية كصورة: البطاقة بتترسم PNG من غير جهاز.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/verse_actions_sheet.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/verse_image_renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const verse = QuranVerse(
    surah: 16,
    ayah: 128,
    uthmani: 'إِنَّ ٱللَّهَ مَعَ ٱلَّذِينَ ٱتَّقَوا۟ وَّٱلَّذِينَ هُم مُّحْسِنُونَ',
    simple: 'ان الله مع الذين اتقوا والذين هم محسنون',
  );

  test('البطاقة بتطلع PNG صالحة بالحجم المطلوب', () async {
    final bytes = await const VerseImageRenderer().render(
      verse: verse,
      surahName: 'النحل',
    );

    expect(bytes.length, greaterThan(20000),
        reason: 'صورة ١٠٨٠×١٣٥٠ فاضية مش منطقية');
    // توقيع PNG: 89 50 4E 47 0D 0A 1A 0A
    expect(bytes.sublist(0, 8),
        <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  });

  testWidgets('القائمة فيها «مشاركة كصورة» وبترسل للنداء الممرَّر',
      (tester) async {
    var shared = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (_) => VerseActionsSheet(
                  verse: verse,
                  surahName: 'النحل',
                  onShareImage: () async => shared++,
                ),
              ),
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    expect(find.text('مشاركة كصورة'), findsOneWidget);
    await tester.tap(find.text('مشاركة كصورة'));
    await tester.pumpAndSettle();

    expect(shared, 1);
  });
}
