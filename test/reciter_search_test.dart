// بحث القارئ (١٠ ديسمبر ٢٠٢٦) + القرّاء الإضافيون من mp3quran.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/reciter_picker.dart';
import 'package:quran_fi/consts/mp3quran_reciters.dart';
import 'package:quran_fi/consts/recitations.dart';
import 'package:quran_fi/l10n/reciter_names_ar.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/services/mp3quran_source.dart';
import 'package:quran_fi/services/tilawa_source.dart';

void main() {
  test('القائمة فيها ١٣ قارئًا أصليًا + ١١ إضافيًا', () {
    expect(recitations.length, 24);
    expect(mp3quranReciters.length, 11);
    final ids = recitations.map((entry) => entry['id']).toList();
    expect(ids.toSet().length, ids.length, reason: 'مفيش معرّف مكرر');
  });

  test('كل قارئ إضافي له اسم عربي وخادم يعمل', () {
    for (final reciter in mp3quranReciters) {
      expect(reciterNamesAr.containsKey(reciter.nameEn), isTrue,
          reason: 'اسم عربي ناقص لـ${reciter.nameEn}');
      expect(mp3quranServerFor(reciter.id), reciter.server);
      expect(Mp3QuranSource.urlFor(reciter.server, 1), endsWith('/001.mp3'));
    }
  });

  test('مصدر التلاوة بيرجّع رابط mp3quran للقرّاء الإضافيين', () async {
    const source = QuranComTilawaSource();
    final url = await source.urlFor(reciterId: 1102, surahNumber: 18);
    expect(url, 'https://cdn.mp3quran.net/audio/maher-muaiqly/r1/018.mp3');
  });

  testWidgets('البحث بيلاقي بالعربي وبالإنجليزي وبيرجع الكل لما يتفضّى',
      (tester) async {
    final reciters = <Recitator>[
      Recitator(id: 1102, name: 'Maher Al Muaiqly', style: 'Murattal'),
      Recitator(id: 1030, name: 'Saad Al Ghamdi', style: 'Murattal'),
      Recitator(id: 7, name: 'Mishari Rashid al-`Afasy', style: 'Murattal'),
    ];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ReciterPickerDialog(
          reciters: reciters,
          selectedId: 1030,
          onPick: (_) {},
        ),
      ),
    ));
    expect(find.text('ماهر المعيقلي'), findsOneWidget);
    expect(find.text('سعد الغامدي'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'معيقلي');
    await tester.pump();
    expect(find.text('ماهر المعيقلي'), findsOneWidget);
    expect(find.text('سعد الغامدي'), findsNothing);

    await tester.enterText(find.byType(TextField), 'ghamdi');
    await tester.pump();
    expect(find.text('سعد الغامدي'), findsOneWidget);
    expect(find.text('ماهر المعيقلي'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('مفيش قارئ بالاسم ده'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.text('ماهر المعيقلي'), findsOneWidget);
    expect(find.text('سعد الغامدي'), findsOneWidget);
    expect(find.text('مشاري راشد العفاسي'), findsOneWidget);
  });
}
