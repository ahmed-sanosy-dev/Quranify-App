// إجراءات الآية: الدوس على آية في صفحة القراءة يفتح قائمتها.
//
// تشغيل الآية لسه مش متوصل (محتاج صوت آية-آية)، فزراره ما بيظهرش خالص لحد ما
// يبقى شغال — مفيش زرار بيكدب.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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

  Future<void> openSheet(
    WidgetTester tester, {
    Future<void> Function()? onPlay,
  }) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (_) => VerseActionsSheet(
                  verse: verse,
                  surahName: 'البقرة',
                  onPlay: onPlay,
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
  }

  test('نص المشاركة فيه الآية واسم السورة ورقم الآية', () {
    final text = verseShareText(verse: verse, surahName: 'البقرة');
    expect(text, contains(verse.uthmani));
    expect(text, contains('البقرة'));
    expect(text, contains('٢٥٥'));
  });

  testWidgets('القائمة فيها تفسير ونسخ ومشاركة وحفظ، ومفيش تشغيل لسه',
      (tester) async {
    await openSheet(tester);

    expect(find.text('تفسير'), findsOneWidget);
    expect(find.text('نسخ'), findsOneWidget);
    expect(find.text('مشاركة'), findsOneWidget);
    expect(find.text('حفظ'), findsOneWidget);
    expect(find.text('تشغيل الآية'), findsNothing,
        reason: 'الصوت لسه مش متوصل — الزرار ما يظهرش قبل ما يشتغل');
  });

  testWidgets('زر التشغيل بيظهر ويشتغل لما يتوصل', (tester) async {
    var played = 0;
    await openSheet(tester, onPlay: () async => played++);

    await tester.tap(find.text('تشغيل الآية'));
    await tester.pumpAndSettle();

    expect(played, 1);
  });

  testWidgets('نسخ بيحط نص الآية في الحافظة', (tester) async {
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

    await openSheet(tester);
    await tester.tap(find.text('نسخ'));
    await tester.pumpAndSettle();

    expect(copied, isNotNull);
    expect(copied, contains(verse.uthmani));
    expect(copied, contains('البقرة'));
  });

  testWidgets('حفظ بيضيف الآية للمحفوظات وبيقدر يشيلها', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const favorites = VerseFavorites();

    await openSheet(tester);
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(await favorites.contains(2, 255), isTrue);

    // فتح تاني: الزر بقى «شيل من المحفوظ».
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    expect(find.text('شيل من المحفوظ'), findsOneWidget);

    await tester.tap(find.text('شيل من المحفوظ'));
    await tester.pumpAndSettle();
    expect(await favorites.contains(2, 255), isFalse);
  });
}
