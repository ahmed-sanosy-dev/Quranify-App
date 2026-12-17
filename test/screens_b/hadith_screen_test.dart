import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/hadith_screen.dart';
import 'package:quran_fi/services/hadith_repository.dart';

import 'sb_harness.dart';

HadithLibrary library({List<HadithItem>? items}) => HadithLibrary(
      collections: const <HadithCollection>[
        HadithCollection(id: 'bukhari', name: 'صحيح البخاري', count: 3),
      ],
      items: items ??
          const <HadithItem>[
            HadithItem(
              collectionId: 'bukhari',
              number: 1,
              text: 'إِنَّمَا الأَعْمَالُ بِالنِّيَّاتِ، وَإِنَّمَا لِكُلِّ امْرِئٍ مَا نَوَى',
            ),
            HadithItem(
              collectionId: 'bukhari',
              number: 2,
              text: 'مَنْ كَانَ يُؤْمِنُ بِاللَّهِ وَالْيَوْمِ الآخِرِ فَلْيَقُلْ '
                  'خَيْرًا أَوْ لِيَصْمُتْ',
            ),
          ],
      searchIndex: const <String>['', ''],
    );

void main() {
  setUpAll(loadSbFonts);

  testWidgets('تحميل: سكيلتون البطاقات', (WidgetTester tester) async {
    sizeSb(tester);
    final Completer<HadithLibrary> pending = Completer<HadithLibrary>();
    await tester.pumpWidget(sbHost(HadithScreenB(load: () => pending.future)));
    await settleSb(tester);

    expect(find.text(SbStrings.hadithLoadingSubtitle), findsOneWidget);
    expect(find.text('صحيح البخاري'), findsNothing);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/hadith_loading.png'),
    );
  });

  testWidgets('فاضي: الباب فارغ — سبب + عمل واحد', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        HadithScreenB(
          load: () async => library(items: const <HadithItem>[]),
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.hadithEmptySubtitle), findsOneWidget);
    expect(find.text(SbStrings.hadithEmptyTitle), findsOneWidget);
    expect(find.text(SbStrings.hadithEmptyAction), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(
      latinDigitTexts(
        tester,
        // اسم المستودع معرّف، مش رقم بيعدّه المستخدم.
        except: <String>{SbStrings.hadithSourceOnly(HadithRepository.sourceName)},
      ),
      isEmpty,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/hadith_empty.png'),
    );
  });

  testWidgets('خطأ: بيسمّي اللي فشل (التنزيل الأول)', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        HadithScreenB(
          load: () => Future<HadithLibrary>.error(StateError('boom')),
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.hadithErrorSubtitle), findsOneWidget);
    expect(find.text(SbStrings.hadithErrorTitle), findsOneWidget);
    expect(find.text(SbStrings.hadithErrorSecondary), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(
      latinDigitTexts(
        tester,
        // اسم المستودع معرّف، مش رقم بيعدّه المستخدم.
        except: <String>{SbStrings.hadithSourceOnly(HadithRepository.sourceName)},
      ),
      isEmpty,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/hadith_error.png'),
    );
  });

  testWidgets('نص طويل: حديث طويل بيلف في البطاقة', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        HadithScreenB(
          load: () async => library(
            items: const <HadithItem>[
              HadithItem(
                collectionId: 'bukhari',
                number: 1,
                text: 'إِنَّمَا الأَعْمَالُ بِالنِّيَّاتِ، وَإِنَّمَا لِكُلِّ امْرِئٍ مَا نَوَى، '
                    'وَمَنْ كَانَتْ هِجْرَتُهُ إِلَى اللَّهِ وَرَسُولِهِ فَهِجْرَتُهُ '
                    'إِلَى اللَّهِ وَرَسُولِهِ، وَمَنْ كَانَتْ هِجْرَتُهُ إِلَى دُنْيَا '
                    'يُصِيبُهَا أَوِ امْرَأَةٍ يَنْكِحُهَا فَهِجْرَتُهُ إِلَى مَا هَاجَرَ إِلَيْهِ',
              ),
            ],
          ),
        ),
      ),
    );
    await settleSb(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('هَاجَرَ إِلَيْهِ'), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(
      latinDigitTexts(
        tester,
        // اسم المستودع معرّف، مش رقم بيعدّه المستخدم.
        except: <String>{SbStrings.hadithSourceOnly(HadithRepository.sourceName)},
      ),
      isEmpty,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/hadith_longtext.png'),
    );
  });

  testWidgets('محتوى: العدّ مرة واحدة ورقم الحديث بأرقام عربية', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(sbHost(HadithScreenB(load: () async => library())));
    await settleSb(tester);

    expect(find.text('حديثان · صحيح البخاري'), findsOneWidget);
    expect(find.text('حديث ١'), findsOneWidget);
    expect(find.text('حديث ٢'), findsOneWidget);
    expect(
      latinDigitTexts(
        tester,
        // اسم المستودع معرّف، مش رقم بيعدّه المستخدم.
        except: <String>{SbStrings.hadithSourceOnly(HadithRepository.sourceName)},
      ),
      isEmpty,
    );
    expect(smallTapTargets(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/hadith_ready.png'),
    );
  });

  testWidgets('النسخ بيحط النص في الحافظة ويقول للمستخدم', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text']
              as String?;
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.pumpWidget(sbHost(HadithScreenB(load: () async => library())));
    await settleSb(tester);

    await tester.tap(find.text(SbStrings.hadithCopy).first);
    await settleSb(tester);

    expect(copied, contains('إِنَّمَا الأَعْمَالُ بِالنِّيَّاتِ'));
    expect(find.text(SbStrings.hadithCopied), findsOneWidget);
  });

  testWidgets('البحث بيفلتر، والبحث اللي مفيش نتيجته بيبان فاضي', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(sbHost(HadithScreenB(load: () async => library())));
    await settleSb(tester);

    await tester.enterText(find.byType(TextField), 'النِّيَّاتِ');
    await settleSb(tester);
    expect(find.textContaining('فَلْيَقُلْ'), findsNothing);

    await tester.enterText(find.byType(TextField), 'كلمة مش موجودة');
    await settleSb(tester);
    expect(find.text(SbStrings.hadithEmptyTitle), findsOneWidget);
  });
}
