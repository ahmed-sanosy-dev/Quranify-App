// الأحاديث: مخزّنة مع التطبيق، بتتحمّل وتُبحث بلا إنترنت، والنصوص كما هي.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/hadith_page.dart';
import 'package:quran_fi/services/hadith_repository.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

class FakeBundle extends AssetBundle {
  FakeBundle(this.data);

  final String data;

  @override
  Future<ByteData> load(String key) async =>
      ByteData.view(Uint8List.fromList(utf8.encode(data)).buffer);

  @override
  Future<String> loadString(String key, {bool cache = true}) async => data;
}

const String fixture = '{"collections":['
    '{"id":"nawawi","name":"الأربعون النووية","count":2},'
    '{"id":"malik","name":"موطأ مالك","count":1}],'
    '"hadiths":['
    '{"c":"nawawi","n":1,"t":"إِنَّمَا الأَعْمَالُ بِالنِّيَّاتِ"},'
    '{"c":"nawawi","n":2,"t":"بُنِيَ الإِسْلَامُ عَلَى خَمْسٍ"},'
    '{"c":"malik","n":1,"t":"الطُّهُورُ شَطْرُ الإِيمَانِ"}]}';

Widget host(Widget child) => MaterialApp(
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('تطبيع البحث يشيل التشكيل ويوحّد الحروف', () {
    expect(normalizeArabicForSearch('إِنَّمَا'), 'انما');
    expect(normalizeArabicForSearch('الأعمال'), 'الاعمال');
    expect(normalizeArabicForSearch('صلاة'), 'صلاه');
    expect(normalizeArabicForSearch('مُصْطَفَى'), 'مصطفي');
    expect(normalizeArabicForSearch('الـلـه'), 'الله');
  });

  test('الملف المخزّن مع التطبيق بيتحمّل كامل: ١٩١١ حديثًا في ٣ كتب', () async {
    final library = await const HadithRepository().load();
    expect(library.items.length, 1911);
    expect(library.collections.length, 3);
    expect(library.collections.map((c) => c.id),
        containsAll(<String>['nawawi', 'qudsi', 'malik']));
    // العدّاد المعلن في الملف لازم يطابق الأحاديث الموجودة فعلًا.
    for (final collection in library.collections) {
      final actual = library.items
          .where((item) => item.collectionId == collection.id)
          .length;
      expect(actual, collection.count, reason: collection.id);
    }
    // كل حديث بنص غير فاضي ورقم موجب.
    for (final item in library.items) {
      expect(item.text.trim(), isNotEmpty);
      expect(item.number, greaterThan(0));
    }
  });

  test('البحث بيلاقي الحديث بالتشكيل وبدونه، ويحترم اختيار الكتاب', () async {
    final library = await const HadithRepository().load();
    final withDiacritics = library.search('الأَعْمَالُ');
    final withoutDiacritics = library.search('الاعمال');
    expect(withDiacritics, isNotEmpty);
    expect(withDiacritics.first.collectionId, 'nawawi');
    expect(withDiacritics.first.number, 1);
    expect(withoutDiacritics.map((item) => item.text),
        containsAll(withDiacritics.map((item) => item.text)));

    final onlyMalik = library.search('الله', collectionId: 'malik');
    expect(onlyMalik, isNotEmpty);
    expect(onlyMalik.every((item) => item.collectionId == 'malik'), isTrue);

    expect(library.search('كوكتيل'), isEmpty);
    // بحث فاضي بيرجّع الكل.
    expect(library.search('').length, library.items.length);
  });

  testWidgets('الصفحة بتعرض القائمة وبتفلتر بالبحث والكتاب', (tester) async {
    await tester.pumpWidget(host(HadithPage(
      repository: HadithRepository(bundle: FakeBundle(fixture)),
    )));
    await tester.pumpAndSettle();

    expect(find.text('٣ حديث'), findsOneWidget);
    expect(find.textContaining('إِنَّمَا'), findsOneWidget);
    expect(find.text('موطأ مالك'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'الطهور');
    await tester.pumpAndSettle();
    expect(find.text('١ حديث'), findsOneWidget);
    expect(find.textContaining('الطُّهُورُ'), findsOneWidget);
    expect(find.textContaining('إِنَّمَا'), findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('الأربعون النووية').first);
    await tester.pumpAndSettle();
    expect(find.text('٢ حديث'), findsOneWidget);
    expect(find.textContaining('الطُّهُورُ'), findsNothing);
  });

  testWidgets('الضغط على حديث بيفتح النص كامل مع الإسناد', (tester) async {
    await tester.pumpWidget(host(HadithPage(
      repository: HadithRepository(bundle: FakeBundle(fixture)),
    )));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('بُنِيَ'));
    await tester.pumpAndSettle();

    expect(find.text('حديث ٢'), findsOneWidget);
    expect(find.textContaining('بُنِيَ الإِسْلَامُ عَلَى خَمْسٍ'), findsOneWidget);
    expect(find.textContaining('fawazahmed0/hadith-api'), findsOneWidget);
    expect(find.textContaining('Unlicense'), findsOneWidget);
  });

  // أطول حديث في الملف (٥٨٣٧ حرفًا) لازم يتعرض كامل بلا فيض في التخطيط.
  testWidgets('أطول حديث في المكتبة بيتعرض كامل بلا فيض', (tester) async {
    late HadithLibrary library;
    await tester.runAsync(() async {
      library = await const HadithRepository().load();
    });
    final longest = library.items.reduce(
        (a, b) => a.text.length >= b.text.length ? a : b);
    expect(longest.text.length, greaterThan(5000));

    await tester.pumpWidget(host(HadithDetailPage(
      item: longest,
      collectionName: library.collectionName(longest.collectionId),
    )));
    await tester.pump();

    expect(tester.takeException(), isNull);
    final rendered = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(rendered.data, longest.text,
        reason: 'النص لازم يتعرض كامل بلا اقتطاع');
  });
}
