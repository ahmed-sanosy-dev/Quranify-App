// صور كارت المشغّل في وضع الآية-آية: العدّاد «الآية ٥ من ٣٠» وزرار التكرار
// قبل وبعد ضبط العدد.
//
// ليه صور من الاختبار مش من المحاكي: تشغيل الصوت على المحاكي بيفشل مرات،
// والكارت ما بيظهرش، فالدليل بيتأخر على حاجة مالهاش علاقة بالتصميم. هنا
// بنرسم نفس الـwidget بنفس التوكنز ونفس الخطوط، والناتج ثابت.
//
// الصور بتتطبع base64 في لوج الـCI على فرع التدقيق بس (زي اختبار إطارات
// المشاركة)، وبتتكتب على القرص لو `TARTEEL_DUMP_SHOTS` متظبّط.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/reading_player_card.dart';
import 'package:quran_fi/themes/app_themes.dart';

Future<void> _loadFamily(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final bytes = File(path).readAsBytesSync();
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFamily('IBMPlexSansArabic', <String>[
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
    ]);
    await _loadFamily('ReemKufi', <String>[
      'assets/fonts/ReemKufi-Regular.ttf',
      'assets/fonts/ReemKufi-Medium.ttf',
    ]);
    // أيقونات Material مش متحمّلة في بيئة `flutter test`، فكانت بتطلع مربعات
    // فاضية. بنحمّلها من SDK نفسه (الملف موجود في كاش Flutter على الـCI).
    final flutterRoot = Platform.environment['FLUTTER_ROOT'];
    if (flutterRoot != null) {
      final icons =
          '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
      if (File(icons).existsSync()) {
        await _loadFamily('MaterialIcons', <String>[icons]);
      }
    }
  });

  testWidgets('كارت المشغّل: العدّاد والتكرار (بدون · ٣ · ∞)', (tester) async {
    final dumpDir = Platform.environment['TARTEEL_DUMP_SHOTS'];
    final logShots =
        (Platform.environment['GITHUB_REF'] ?? '').contains('player-audit');
    if (dumpDir != null && dumpDir.isNotEmpty) {
      Directory(dumpDir).createSync(recursive: true);
    }

    final theme = kMihrabTheme.themeData;

    // عرضين: ٣٩٠ (الكارت ٣٥٨) و٣٢٠ (الكارت ٢٨٨ = العرض − حاشية ١٦×٢).
    final overflows = <String>[];

    Future<void> shot(String name,
        {required int repeatTimes,
        double cardWidth = 358,
        double textScale = 1.0}) async {
      // شاشة حقيقية بعرض الكارت + الحاشية: الكارت بيقرا «ضيق ولا لأ» من
      // عرض الشاشة (MediaQuery)، فلازم مقاس الشاشة يطابق الكارت في الصورة.
      tester.view.physicalSize = Size(cardWidth + 32, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: theme.colorScheme.surface,
            body: Center(
              child: RepaintBoundary(
                key: key,
                // هامش ٢٤ حوالين الكارت: ظل زرار التشغيل (`boxShadow` بتمويه
                // ١٦ وإزاحة ٤) بيرسم بره حدود الكارت، والالتقاط على حدود
                // الكارت كان بيقصّه بخط مستقيم — يبان كأنه عيب تصميم وهو
                // حدود صورة. الهامش بيخلّي الظل يتلاشى طبيعي زي الشاشة.
                child: Container(
                  padding: const EdgeInsets.all(24),
                  color: theme.colorScheme.surface,
                  child: SizedBox(
                    width: cardWidth,
                    child: ReadingPlayerCard(
                      availableWidth: cardWidth,
                      reciterName: 'مشاري راشد العفاسي',
                      statusLine: 'الآية ٥ من ٣٠',
                      playing: true,
                      progress: 0.42,
                      onPlayPause: () {},
                      onPrevious: () {},
                      onNext: () {},
                      repeatTimes: repeatTimes,
                      onRepeat: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      // overflow مش «شكل»: RenderFlex overflow بيرمي استثناء في الاختبار.
      final exception = tester.takeException();
      if (exception != null) overflows.add('$name: $exception');
      // ignore: avoid_print
      print('overflow $name card=$cardWidth scale=$textScale '
          '=${exception == null ? 'none' : 'OVERFLOW'}');

      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      Uint8List? png;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 3);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        png = data!.buffer.asUint8List();
        image.dispose();
      });
      // قياس بلوك النص: ارتفاعه، وارتفاع الصف اللي لازم يدخل فيه، وارتفاع
      // الكارت، وهل الاسم اتقصّ. الأرقام من الشجرة مش من الورقة.
      final nameFinder = find.text('مشاري راشد العفاسي');
      final nameWidget = tester.widget<Text>(nameFinder);
      final para = tester.renderObject<RenderParagraph>(nameFinder);
      final nameRect = tester.getRect(nameFinder);
      final statusRect = tester.getRect(find.text('الآية ٥ من ٣٠'));
      final rowRect = tester.getRect(find
          .descendant(
              of: find.byType(ReadingPlayerCard), matching: find.byType(Row))
          .first);
      final cardRect = tester.getRect(find.byType(ReadingPlayerCard));
      // ignore: avoid_print
      final statusPara =
          tester.renderObject<RenderParagraph>(find.text('الآية ٥ من ٣٠'));
      final layout = find
              .byKey(const ValueKey<String>('card-layout-stacked'))
              .evaluate()
              .isNotEmpty
          ? 'stacked'
          : 'row';
      print('name_block $name card=$cardWidth scale=$textScale '
          'layout=$layout '
          'nameTrunc=${para.didExceedMaxLines} statusTrunc=${statusPara.didExceedMaxLines} '
          'fontSize=${nameWidget.style!.fontSize} '
          'lines=${nameWidget.maxLines} '
          'truncated=${para.didExceedMaxLines} '
          'nameH=${nameRect.height.toStringAsFixed(1)} '
          'statusH=${statusRect.height.toStringAsFixed(1)} '
          'blockH=${(statusRect.bottom - nameRect.top).toStringAsFixed(1)} '
          'rowH=${rowRect.height.toStringAsFixed(1)} '
          'marginH=${(rowRect.height - (statusRect.bottom - nameRect.top)).toStringAsFixed(1)} '
          'cardH=${cardRect.height.toStringAsFixed(1)}');

      final bytes = png!;
      // ignore: avoid_print
      print('shot=$name bytes=${bytes.length}');
      if (dumpDir != null && dumpDir.isNotEmpty) {
        File('$dumpDir/$name.png').writeAsBytesSync(bytes);
      }
      if (logShots) {
        final b64 = base64Encode(bytes);
        // ignore: avoid_print
        print('B64_BEGIN $name bytes=${bytes.length} chars=${b64.length}');
        for (var i = 0; i < b64.length; i += 120) {
          // ignore: avoid_print
          print('B64 ${b64.substring(i, math.min(i + 120, b64.length))}');
        }
        // ignore: avoid_print
        print('B64_END $name');
      }
    }

    // ١) العدّاد ظاهر، والتكرار مش مضبوط (الزرار بلون النص الثانوي).
    await shot('player_card_repeat_off', repeatTimes: 0);
    expect(find.text('الآية ٥ من ٣٠'), findsOneWidget);
    // ٢) التكرار ٣: الزرار بلون التمييز والرقم ظاهر.
    await shot('player_card_repeat_3', repeatTimes: 3);
    expect(find.text('٣'), findsOneWidget);
    // ٣) بلا نهاية.
    await shot('player_card_repeat_inf', repeatTimes: -1);
    expect(find.text('∞'), findsOneWidget);

    // نفس الحالات على ٣٢٠ عرض (أصغر شاشة مدعومة): الكارت ٢٨٨، والصف
    // لازم يستوعب ٣٢+٤٠+٣٢+٤٨ + فراغات + نص من غير قص.
    await shot('player_card_320_repeat_3', repeatTimes: 3, cardWidth: 288);
    await shot('player_card_320_repeat_off', repeatTimes: 0, cardWidth: 288);
    // تكبير خط النظام: ١٣٠٪ و٢٠٠٪ على ٣٢٠ — الكارت بياخد ارتفاعه من
    // `minHeight` فبيكبر بدل ما الاسم يتقصّ، ومفيش تثبيت لمقياس النظام.
    await shot('player_card_320_scale130', repeatTimes: 3,
        cardWidth: 288, textScale: 1.3);
    await shot('player_card_320_scale200', repeatTimes: 3,
        cardWidth: 288, textScale: 2.0);
    await shot('player_card_320_scale300', repeatTimes: 3,
        cardWidth: 288, textScale: 3.0);
    expect(overflows, isEmpty, reason: 'overflow في: $overflows');
  });
}
