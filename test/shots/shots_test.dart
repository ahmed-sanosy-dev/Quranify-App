// التقاط صور الشاشات بأداة goldens.
// التشغيل: flutter test --update-goldens test/shots/shots_test.dart
// المقاس المعتمد: 390×844 منطقي (1170×2532 بكسل عند كثافة ٣).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_service/audio_service.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/components/adhan_exact_banner.dart';
import 'package:quran_fi/components/hijri_banner.dart';
import 'package:quran_fi/components/player_shapes.dart';
import 'package:quran_fi/components/reciter_picker.dart';
import 'package:quran_fi/components/sound_icon.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/notifiers/play_button_notifier.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/verse_player.dart';
import 'package:quran_fi/services/verse_player_service.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/pages/settings_page.dart';
import '../support/app_fonts.dart';
import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/pages/about_page.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/pages/downloads_page.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/pages/tafsir_sheet.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import '../helpers/fake_adhan_alarms.dart';
import 'package:quran_fi/services/playback_speed.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/pages/asma_allah_page.dart';
import 'package:quran_fi/pages/hadith_page.dart';
import 'package:quran_fi/pages/tilawa_video_page.dart' show TilawaVideoPage;
import 'package:quran_fi/pages/radio_page.dart';
import 'package:quran_fi/consts/video_lectures.dart';
import 'package:quran_fi/pages/videos_page.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:quran_fi/pages/qibla_page.dart';
import 'package:quran_fi/pages/reminders_page.dart';
import 'package:quran_fi/services/compass.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/reminder_plan.dart';
import 'package:quran_fi/services/reminder_planner.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/services/mp3quran_source.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/notifiers/progress_notifier.dart';
import 'package:quran_fi/pages/surah_page.dart';
import 'package:quran_fi/pages/surahs_page.dart';
import 'package:quran_fi/services/azkar_progress.dart';
import 'package:quran_fi/services/azkar_repository.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_fi/services/tafsir_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_audio_handler.dart';

/// الثيم اللي المجموعة بتصوّره: **الافتراضي اللي التطبيق بيشحنه**.
///
/// ١٦ ديسمبر ٢٠٢٦: كانت بتصوّر `TarteelTokens.dark` — لوحة «ليلي» القديمة —
/// بينما الافتراضي «ليلة المحراب». يعني ٣٣ جولدن بيثبّتوا ثيم مش اللي
/// المستخدم الجديد بيشوفه، وأي إصلاح في الثيم الحقيقي ما كانش بيوصلهم.
/// المصدر الوحيد المسموح: `kDefaultTarteelTheme`. في `shots_theme_source_test`
/// حارس بيفشل لو اتغيّر.
final TarteelThemeSpec shotsTheme = kDefaultTarteelTheme;

const Size kLogical = Size(390, 844);

Widget host(Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
        palette: shotsTheme.palette,
        brightness: shotsTheme.brightness,
      ),
      home: child,
    );

/// مسار خط أيقونات Flutter — بيتحل من SDK اللي بيشغّل الاختبار نفسه.
///
/// ١٦ ديسمبر ٢٠٢٦: كان مسارًا مطلقًا `/downloads/sdk/flutter/...` مش موجود
/// لا على الجهاز ولا على CI، فالمجموعة كانت **بتتخطى في صمت** — ٣٨ إطار
/// ذهبي محدش شغّلهم ولا مرة، و١٣ منهم كانوا متغيّرين.
///
/// المسار بيتجاب من `FLUTTER_ROOT` (بتحطه `subosito/flutter-action` على CI)،
/// وإلا من مكان `dart` نفسه: `<sdk>/bin/cache/dart-sdk/bin/dart`.
String? resolveIconFontPath() {
  const leaf = 'artifacts/material_fonts/MaterialIcons-Regular.otf';
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && File('$root/bin/cache/$leaf').existsSync()) {
    return '$root/bin/cache/$leaf';
  }
  // مش من مكان `dart` بمسافة ثابتة: `flutter_tester` بيقعد في
  // `bin/cache/artifacts/engine/<platform>/`، والـdart في
  // `bin/cache/dart-sdk/bin/`. فبنطلع من الشجرة لحد ما نلاقي الـSDK.
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    for (final candidate in <String>[
      '${dir.path}/bin/cache/$leaf',
      '${dir.path}/cache/$leaf',
    ]) {
      if (File(candidate).existsSync()) return candidate;
    }
    if (dir.parent.path == dir.path) break;
    dir = dir.parent;
  }
  return null;
}

final String? kIconsPath = resolveIconFontPath();

final GlobalKey _settingsKey = GlobalKey();

Future<void> loadFonts() async {
  // خطوط التطبيق كلها (عناوين + نص + قرآن) من نفس البايتات على أي جهاز،
  // عشان الجولدن ما يقيسش بخط النظام. التفاصيل في test/support/app_fonts.dart.
  await loadAppFonts();
  final icons = FontLoader('MaterialIcons')
    ..addFont(
        File(kIconsPath!).readAsBytes().then((b) => ByteData.view(b.buffer)));
  await icons.load();
}

void size(WidgetTester tester) {
  tester.view.physicalSize = kLogical * 3;
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> settle(WidgetTester tester, {int frames = 40}) async {
  for (var i = 0; i < frames; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
}

/// تكتب صورة الشاشة كملف بدل مقارنة golden (للشاشات المتحركة).
Future<void> writeShot(
    WidgetTester tester, GlobalKey boundaryKey, String name) async {
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    // ١٦ ديسمبر ٢٠٢٦: كان `/downloads/shots/` — مسار مطلق مش موجود على CI،
    // والاختبارات دي كانت بتقع بـ`Permission denied` أول ما المجموعة اشتغلت.
    final file = File('${Directory.systemTemp.path}/tarteel-shots/$name');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// مقارنة صور بتحتمل ضجيج الـanti-aliasing، ومش بتحتمل تغيير حقيقي.
///
/// ١٦ ديسمبر ٢٠٢٦: `qibla.png` كان بيفشل بـ**٥ بكسل** فرقها **١** في قناة
/// واحدة — تقريب بكسل مش تغيير تصميم. والمقارنة الافتراضية بترفض أي بكسل
/// مختلف، فحارس بيقف على ضجيج بيخلّي الناس تقفله.
///
/// القاعدة: بكسل بيتحسب مختلف لو أي قناة فرقتها أكبر من [_maxChannelDelta].
/// وعدد البكسلات دي مسموح لحد [_maxDiffPixels]. أي تغيير لون أو شكل حقيقي
/// (شيب، أيقونة، نص) بيطلع بكسلات بفروق أكبر من ٣ وبعدد أكبر من ٤٠.
class AaTolerantComparator implements GoldenFileComparator {
  AaTolerantComparator(this._inner);

  final GoldenFileComparator _inner;

  // صفر تسامح: الجولدن بيقول «تمام» على اللي شايفه بالظبط. اتقاس إن ١ بكسل
  // كان بيعدّي و٤١ بيقع، يعني الجارد كان بيعدّي تغيير مش شايفه.
  static const int _maxChannelDelta = 0;
  static const int _maxDiffPixels = 0;

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) =>
      _inner.update(golden, imageBytes);

  @override
  Uri getTestUri(Uri key, int? version) => _inner.getTestUri(key, version);

  Future<ui.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    // `getGoldenBytes` موجودة على LocalFileComparator مش على الواجهة.
    final goldenBytes = Uint8List.fromList(
        await (_inner as LocalFileComparator).getGoldenBytes(golden));
    final actual = await _decode(imageBytes);
    final expected = await _decode(goldenBytes);
    if (actual.width != expected.width || actual.height != expected.height) {
      debugPrint('GOLDEN $golden: المقاس اتغيّر '
          '${expected.width}x${expected.height} → '
          '${actual.width}x${actual.height}');
      return false;
    }
    final a = (await actual.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final b = (await expected.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    var differing = 0;
    for (var i = 0; i < a.lengthInBytes; i += 4) {
      if ((a.getUint8(i) - b.getUint8(i)).abs() > _maxChannelDelta ||
          (a.getUint8(i + 1) - b.getUint8(i + 1)).abs() > _maxChannelDelta ||
          (a.getUint8(i + 2) - b.getUint8(i + 2)).abs() > _maxChannelDelta) {
        differing++;
      }
    }
    final percent = 100.0 * differing / (actual.width * actual.height);
    debugPrint('GOLDEN $golden: $differing بكسل مختلف '
        '(${percent.toStringAsFixed(3)}%)، المسموح $_maxDiffPixels');
    return differing <= _maxDiffPixels;
  }
}

/// تحديث الجولدن — مقفول دلوقتي.
///
/// اتفتح مرة واحدة (٢٢ ديسمبر ٢٠٢٦) لما كارت المشغّل كبر ٦٢ → ٧٠dp عشان
/// زرار التشغيل ٤٠dp يحوي ظلّه ويسيب فراغ للشريط، فالصورة المرجعية
/// `test/shots/mushaf-player.png` بقت قديمة. الصورة الجديدة اتولّدت في الـCI،
/// اتراجعت بالعين (القوس السفلي جوه الحد، والهالة محتواة، والشريط تحت
/// الزرار بفراغ)، واتكمّتت في الريبو. لو احتجت توليد تاني: خليها true،
/// شوف `B64_BEGIN golden_mushaf_player` في اللوج، وبعدها رجّعها false.
const bool kRegenGolden = false;

void main() {
  // ignore: avoid_print
  if (kRegenGolden) {
    autoUpdateGoldenFiles = true;
    print('golden_regen=on');
  }

  TestWidgetsFlutterBinding.ensureInitialized();
  // تاريخ هجري ثابت: الجولدن المتسجّل «٨ رجب ١٤٤٨» = ١٧ ديسمبر ٢٠٢٦.
  // من غير التثبيت، كل جولدن فيه سطر التاريخ بيفشل بعد يومين.
  HijriBanner.debugToday = DateTime(2026, 12, 17);
  tearDownAll(() => HijriBanner.debugToday = null);
  // قاعدة بيانات المناطق الزمنية — الجولدنهات بتتوقّت بجدار القاهرة.
  tzdata.initializeTimeZones();
  goldenFileComparator = AaTolerantComparator(goldenFileComparator);
  // مفيش تخطي: مجموعة صور بتتخطى لما حاجة ناقصة = مجموعة بتقول «تمام» وهي
  // مش بتقيس. الخط الناقص عيب في البيئة، والاختبار بيفشل ويقول السبب.
  if (kIconsPath == null) {
    test('خط أيقونات Flutter مطلوب لصور الـgolden', () {
      fail('مالقيتش MaterialIcons-Regular.otf. جرّب `flutter precache`، أو '
          'شغّل عبر Flutter SDK اللي بيحط FLUTTER_ROOT. '
          'المرشّحات: FLUTTER_ROOT و${Platform.resolvedExecutable}');
    });
    return;
  }
  late List<AzkarSection> sections;
  late QuranMushaf mushaf;
  late MushafPages mushafPages;
  setUpAll(() async {
    await loadFonts();
    sections = await const AzkarRepository().load();
    mushaf = await const QuranRepository().load();
    mushafPages = await MushafPages.load(mushaf: mushaf);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (GetIt.instance.isRegistered<PageManager>()) {
      GetIt.instance.unregister<PageManager>();
    }
    if (GetIt.instance.isRegistered<AudioHandler>()) {
      GetIt.instance.unregister<AudioHandler>();
    }
    GetIt.instance.registerSingleton<AudioHandler>(FakeAudioHandler());
    GetIt.instance.registerLazySingleton<PageManager>(() => PageManager());
    // مدير تنزيلات حتى يظهر زر التنزيل في المشغل (ت٣).
    if (GetIt.instance.isRegistered<DownloadManager>()) {
      GetIt.instance.unregister<DownloadManager>();
    }
    GetIt.instance.registerSingleton<DownloadManager>(DownloadManager(
      source: Mp3QuranSource(directory: () async => Directory.systemTemp),
      isSupported: true,
    ));
  });

  testWidgets('home with khatma entry', (tester) async {
    size(tester);
    final provider = ViewShapeProvider();
    await provider.load();
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: provider,
      child: host(Scaffold(
          body: SurahsPage(
        surahIconKey: GlobalKey(),
        surahs: [
          Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة'),
          Surah(id: 2, title: 'Al-Baqarah', arabicTitle: 'البقرة'),
          Surah(id: 3, title: 'Aal-Imran', arabicTitle: 'آل عمران'),
          Surah(id: 18, title: 'Al-Kahf', arabicTitle: 'الكهف'),
          Surah(id: 36, title: 'Ya-Sin', arabicTitle: 'يس'),
        ],
        isFavoritesPage: false,
        isListView: true,
        // تاريخ ثابت: «ورد النهاردة» بيتغيّر كل يوم، والجولدن كان بيتبعه.
        now: DateTime(2026, 12, 16, 9),
      ))),
    ));
    await settle(tester, frames: 25);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('home-khatma.png'));
  });

  // عيب ع٢: «كمّل من حيث وقفت» أول ما يفتح التطبيق بعد إغلاقه.
  testWidgets('home with resume card', (tester) async {
    size(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'lastSession': jsonEncode(<String, Object>{
        'surahId': 18,
        'surahTitle': 'Al-Kahf',
        'arabicTitle': 'الكهف',
        'positionMs': 512000,
        'updatedAtMs': 1796924032681,
        'reciterId': 7,
        'totalMs': 1500000,
      }),
    });
    final manager = GetIt.instance<PageManager>();
    manager.init();
    final provider = ViewShapeProvider();
    await provider.load();
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: provider,
      child: host(Scaffold(
          body: SurahsPage(
        surahIconKey: GlobalKey(),
        surahs: [
          Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة'),
          Surah(id: 2, title: 'Al-Baqarah', arabicTitle: 'البقرة'),
          Surah(id: 18, title: 'Al-Kahf', arabicTitle: 'الكهف'),
        ],
        isFavoritesPage: false,
        isListView: true,
        // تاريخ ثابت: «ورد النهاردة» بيتغيّر كل يوم، والجولدن كان بيتبعه.
        now: DateTime(2026, 12, 16, 9),
      ))),
    ));
    await settle(tester, frames: 25);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('home-resume.png'));
  });

  testWidgets('azkar section with counter and done', (tester) async {
    size(tester);
    final section = sections.firstWhere(
        (s) => s.items.where((i) => i.arabic.isNotEmpty).length >= 2);
    // تقدّم محفوظ مسبقًا: عدّاد ٣ على الذكر الأول مع علامة «تم»، وعدّاد ١ على
    // الثاني — نفس الحالة اللي بتوصل بعد الاستخدام.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'azkarProgress': jsonEncode(<String, Object>{
        'counts': <String, int>{
          AzkarProgress.keyOf(section.id, 0): 3,
          AzkarProgress.keyOf(section.id, 1): 1,
        },
        'done': <String>[AzkarProgress.keyOf(section.id, 0)],
      }),
    });
    await tester.pumpWidget(host(AzkarSectionPage(section: section)));
    await settle(tester, frames: 25);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('azkar-counter.png'));
  });

  testWidgets('khatma create flow', (tester) async {
    size(tester);
    await tester.pumpWidget(host(const KhatmaPage()));
    await settle(tester, frames: 40);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('khatma-create.png'));
  });

  testWidgets('azkar translation expanded', (tester) async {
    size(tester);
    final section = sections.firstWhere(
        (s) => s.items.where((i) => i.arabic.isNotEmpty).length >= 1);
    await tester.pumpWidget(host(AzkarSectionPage(section: section)));
    await settle(tester, frames: 20);
    final toggle = find.text('الترجمة');
    expect(toggle, findsWidgets);
    await tester.tap(toggle.first);
    await tester.pump();
    await settle(tester, frames: 3);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('azkar-translation.png'));
  });

  // صفحة المصحف كاملة والمشغّل ظاهر فيها — أقرب حاجة لفريم المصمّم،
  // بدل هارنس `PlayerProgress` المعزول اللي بيرسم صفر نصوص.
  testWidgets('mushaf page with the player running', (tester) async {
    size(tester);
    final handler = FakeAudioHandler();
    final player = VersePlayer(
      handler: handler,
      resolveUrl: (s, a) async => Uri.parse('https://example.invalid/ayah.mp3'),
    )..wordByWord = false;
    if (getIt.isRegistered<VersePlayerService>()) {
      getIt.unregister<VersePlayerService>();
    }
    getIt.registerSingleton<VersePlayerService>(
        VersePlayerService(handler: handler, player: player));
    addTearDown(() {
      if (getIt.isRegistered<VersePlayerService>()) {
        getIt.unregister<VersePlayerService>();
      }
    });

    await tester.pumpWidget(host(MushafPagesPage(
      mushaf: mushaf,
      pages: mushafPages,
      initialPage: 42,
    )));
    await tester.pump();
    await settle(tester, frames: 4);

    await tester.runAsync(() => player.playFrom(
        surah: 2, ayah: 255, lastAyah: 255, surahName: 'البقرة'));
    player.progress.value = 0.42;
    handler.playbackState.add(PlaybackState(
        playing: true, processingState: AudioProcessingState.ready));
    await settle(tester, frames: 8);

    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('mushaf-player.png'));
    if (kRegenGolden) {
      // الصورة اللي اتكتبت دلوقتي بتتطبع في اللوج كـbase64: ملفات الـrunner
      // بتضيع، والجولدن لازم يتكمّت في الريبو.
      final bytes = File('test/shots/mushaf-player.png').readAsBytesSync();
      final b64 = base64Encode(bytes);
      // ignore: avoid_print
      print('B64_BEGIN golden_mushaf_player bytes=${bytes.length}');
      for (var i = 0; i < b64.length; i += 120) {
        // ignore: avoid_print
        print('B64 ${b64.substring(i, i + 120 > b64.length ? b64.length : i + 120)}');
      }
      // ignore: avoid_print
      print('B64_END golden_mushaf_player');
    }
  });

  // سطح «فتحت سورة من التبويب»: بعد التجميع التبويب بيفتح MushafPagesPage
  // على أول صفحة فيها السورة (البقرة = ٢)، مش سطح السورة المبسّط.
  testWidgets('mushaf opened from the tab', (tester) async {
    size(tester);
    final firstPage = mushafPages.pageOfVerse(2, 1);
    expect(firstPage, 2, reason: 'أول صفحة في البقرة لازم تكون ٢');
    await tester.pumpWidget(host(MushafPagesPage(
      mushaf: mushaf,
      pages: mushafPages,
      initialPage: firstPage,
    )));
    await tester.pump();
    await settle(tester, frames: 6);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('mushaf-from-tab.png'));
  });

  testWidgets('mushaf page 42', (tester) async {
    size(tester);
    await tester.pumpWidget(host(MushafPagesPage(
      mushaf: mushaf,
      pages: mushafPages,
      initialPage: 42,
    )));
    await tester.pump();
    await settle(tester, frames: 4);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('mushaf-page42.png'));
  });

  // «عن التطبيق» كاملة من فوق لتحت في صورة واحدة (شاشة طويلة).
  testWidgets('about page full height', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 2400 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(const AboutPage()));
    await tester.pump();
    await settle(tester, frames: 4);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('about-full.png'));
  });

  // أعلى «عن التطبيق» من غير أي زحلقة: إثبات إن الصفحة بتبدأ من أولها.
  testWidgets('about page top no scroll', (tester) async {
    size(tester);
    await tester.pumpWidget(host(const AboutPage()));
    await tester.pump();
    await settle(tester, frames: 4);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('about-top.png'));
  });

  // نسبة نص تنزيل (CC BY 3.0) في «عن التطبيق».
  testWidgets('about page tanzil attribution', (tester) async {
    size(tester);
    await tester.pumpWidget(host(const AboutPage()));
    await tester.pump();
    await settle(tester, frames: 4);
    final target = find.text('رخصة نص تنزيل (CC BY 3.0)');
    await tester.scrollUntilVisible(target, 120,
        scrollable: find.byType(Scrollable).first);
    // نرجع لفوق شوية عشان أول سطر من النص يبان كامل مش مقطوع.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 170));
    await tester.pump();
    await tester.pump();
    await settle(tester, frames: 4);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('about-tanzil.png'));
  });

  // ترتيب «عن التطبيق»: مصدر النص فوق، ورخصة MIT بلوك مطوي مقفول.
  testWidgets('about page support and collapsed licence', (tester) async {
    size(tester);
    await tester.pumpWidget(host(const AboutPage()));
    await tester.pump();
    await settle(tester, frames: 4);
    final target = find.text('رخصة MIT');
    await tester.scrollUntilVisible(target, 160,
        scrollable: find.byType(Scrollable).first);
    await tester.pump();
    await settle(tester, frames: 4);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('about-licence-collapsed.png'));
  });

  // عيب ١: قائمة الأصوات بقت ٨ أصوات (الأصلية + CC0).
  testWidgets('sound picker with eight sounds', (tester) async {
    size(tester);
    final provider = ViewShapeProvider();
    await provider.load();
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: provider,
      child: host(const SurahPage()),
    ));
    await tester.pump();
    await settle(tester, frames: 6);
    // مستوى جزئي عشان اتجاه تعبئة الشريط (يمين ← شمال) يبان في الصورة.
    GetIt.instance.get<PageManager>().quranVolume.value = 0.55;
    await tester.tap(find.byType(SoundIcon));
    await tester.pump();
    await settle(tester, frames: 4);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('sounds-picker.png'));
  });

  // عيب ٦: صورة المشغل الأصلية رجعت من تاريخ الريبو (assets/images/quran.jpg).
  testWidgets('player screen original cover', (tester) async {
    size(tester);
    // ١٧ ديسمبر ٢٠٢٦: اللقطة كانت بتصوّر المشغّل **من غير سورة** — فمفيش
    // اسم سورة على الشاشة، وده اتبعت على إنه عيب في الشاشة وهو عيب في
    // اللقطة. الهارنس بقى يزرع عنصر مشغّل حقيقي زي اللي المستخدم بيشوفه.
    final handler = GetIt.instance<AudioHandler>() as FakeAudioHandler;
    const seeded = MediaItem(
      id: '004',
      title: 'النساء',
      album: 'مشاري راشد العفاسي',
      artist: 'مشاري راشد العفاسي',
      duration: Duration(minutes: 12, seconds: 5),
      extras: {'arabicTitle': 'النساء', 'url': 'https://x/004.mp3'},
    );
    handler.queue.add(const <MediaItem>[seeded]);
    handler.mediaItem.add(seeded);
    handler.playbackState.add(PlaybackState(
      playing: false,
      processingState: AudioProcessingState.ready,
      updatePosition: Duration.zero,
      updateTime: DateTime(2026, 12, 17, 12),
      speed: 1.0,
    ));
    final pm = GetIt.instance<PageManager>();
    pm.currentSurahArabicTitleNotifier.value = 'النساء';
    // مدة حقيقية: جولدن على «٠:٠٠ / ٠:٠٠» بيثبت صفر حاجة — الاتنين ممكن
    // يكونوا قيم نائبة وشكلهم صح. ١:٢٣ من ١٢:٠٥ بيثبت إن الأرقام العربي-هندية
    // بتترسم وإن خانة الدقائق مش بتتكسر.
    pm.progressNotifier.value = const ProgressBarState(
      current: Duration(minutes: 1, seconds: 23),
      buffered: Duration(minutes: 1, seconds: 23),
      total: Duration(minutes: 12, seconds: 5),
    );
    final provider = ViewShapeProvider();
    await provider.load();
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: provider,
      child: host(const SurahPage()),
    ));
    await tester.pump();
    await settle(tester, frames: 6);
    for (final e in tester.widgetList(find.byType(Text))) {
      final t = e as Text;
      final d = t.data ?? '';
      if (d.contains('٠') ||
          d.contains(':') ||
          d.contains('…') ||
          d.contains('...')) {
        final r = tester.getRect(find.byWidget(t));
        // ignore: avoid_print
        print('GOLDEN_TEXT "$d" w=${r.width.toStringAsFixed(1)} '
            'h=${r.height.toStringAsFixed(1)} overflow=${t.overflow} '
            'maxLines=${t.maxLines}');
      }
    }
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('player-original-cover.png'));
  });

  // عيب ع١ (١.٠.٣): الشريط كان واقف على ٠٠:٠٠ والتلاوة شغالة. الصورة دي
  // بتشغّل حالة مشغّل حقيقية (١:٢٣ من ٥:٠٠) وتشوف الشريط بيقول إيه.
  // بتتكتب كملف في /downloads/shots مش كـ golden: خلفية المشغل فيها جزيئات
  // عشوائية، فمقارنة البكسلات بين تشغيلين بتفشل بلا معنى.
  testWidgets('player seek bar shows real position', (tester) async {
    size(tester);
    final handler = GetIt.instance<AudioHandler>() as FakeAudioHandler;
    final pageManager = GetIt.instance<PageManager>();
    pageManager.init();
    handler.queue.add(const <MediaItem>[
      MediaItem(
        id: '001',
        title: 'Al-Fatihah',
        duration: Duration(minutes: 5),
        extras: {'arabicTitle': 'الفاتحة', 'url': 'https://x/001.mp3'},
      )
    ]);
    handler.mediaItem.add(const MediaItem(
      id: '001',
      title: 'Al-Fatihah',
      duration: Duration(minutes: 5),
      extras: {'arabicTitle': 'الفاتحة', 'url': 'https://x/001.mp3'},
    ));
    handler.playbackState.add(PlaybackState(
      playing: true,
      processingState: AudioProcessingState.ready,
      updatePosition: const Duration(minutes: 1, seconds: 23),
      // وقت ثابت: `DateTime.now()` هنا بيخلّي موضع التشغيل المحسوب
      // يتغيّر بالساعة الحقيقية — جولدن بيقرا الساعة.
      updateTime: DateTime(2026, 12, 16, 12),
      speed: 1.0,
    ));
    final provider = ViewShapeProvider();
    await provider.load();
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: boundaryKey,
      child: ChangeNotifierProvider<ViewShapeProvider>.value(
        value: provider,
        child: host(const SurahPage()),
      ),
    ));
    await tester.pump();
    await settle(tester, frames: 6);

    final current = pageManager.progressNotifier.value.current;
    expect(current.inSeconds, greaterThanOrEqualTo(83),
        reason: 'الشريط لازم يعكس موضع المشغّل، مش ٠٠:٠٠');
    await writeShot(tester, boundaryKey, 'player-seek-position.png');

    // نوقف التشغيل بعد الصورة عشان مؤقّت الموضع يتقفل قبل نهاية الاختبار.
    handler.playbackState
        .add(handler.playbackState.value.copyWith(playing: false));
    await tester.pump();
  });

  // ت٣: شاشة التنزيلات فاضية بشرح واضح إزاي المستخدم ينزّل سورة.
  // ت٦: شاشة تذكيرات المواعيد — تذكيرات مفعّلة ومقفولة وتذكير من المستخدم.
  testWidgets('reminders page with plan', (tester) async {
    size(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{
      ReminderPlan.prefsKey: <String>[
        '{"id":"wird","kind":"wird","title":"ورد القرآن","body":"وقت وردك اليومي. افتح ترتيل واقرأ صفحتك.","hour":20,"minute":0,"enabled":true,"weekdays":[]}',
        '{"id":"morning","kind":"morningAzkar","title":"أذكار الصباح","body":"ابدأ يومك بأذكار الصباح.","hour":6,"minute":30,"enabled":false,"weekdays":[]}',
        '{"id":"evening","kind":"eveningAzkar","title":"أذكار المساء","body":"وقت أذكار المساء.","hour":18,"minute":30,"enabled":true,"weekdays":[]}',
        '{"id":"khatma","kind":"khatma","title":"ورد الختمة","body":"لسه صفحتك النهاردة مستنية.","hour":21,"minute":0,"enabled":false,"weekdays":[]}',
        '{"id":"friday_kahf","kind":"fridayKahf","title":"سورة الكهف","body":"يوم الجمعة: اقرأ سورة الكهف.","hour":9,"minute":0,"enabled":true,"weekdays":[5]}',
        '{"id":"custom-1","kind":"custom","title":"مراجعة الحفظ","body":"راجع صفحة جديدة من حفظك.","hour":17,"minute":15,"enabled":true,"weekdays":[]}',
      ],
    });
    if (GetIt.instance.isRegistered<ReminderPlan>()) {
      GetIt.instance.unregister<ReminderPlan>();
    }
    if (GetIt.instance.isRegistered<ReminderPlanner>()) {
      GetIt.instance.unregister<ReminderPlanner>();
    }
    final plan = ReminderPlan();
    GetIt.instance.registerSingleton<ReminderPlan>(plan);
    GetIt.instance.registerSingleton<ReminderPlanner>(
        ReminderPlanner(plan: plan, gateway: _ShotGateway()));
    await tester.pumpWidget(host(const RemindersPage()));
    await settle(tester, frames: 12);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('reminders-page.png'));
  });

  // ترحيل تذكير الورد القديم: التذكير القديم ٩:٣٠م بقى مفعّلًا في الشاشة.
  testWidgets('reminders page after legacy migration', (tester) async {
    size(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'reminderHour': 21,
      'reminderMinute': 30,
      'reminderEnabled': true,
    });
    if (GetIt.instance.isRegistered<ReminderPlan>()) {
      GetIt.instance.unregister<ReminderPlan>();
    }
    if (GetIt.instance.isRegistered<ReminderPlanner>()) {
      GetIt.instance.unregister<ReminderPlanner>();
    }
    final plan = ReminderPlan();
    GetIt.instance.registerSingleton<ReminderPlan>(plan);
    GetIt.instance.registerSingleton<ReminderPlanner>(
        ReminderPlanner(plan: plan, gateway: _ShotGateway()));
    await tester.pumpWidget(host(const RemindersPage()));
    await settle(tester, frames: 12);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('reminders-page-migrated.png'));
  });

  // القبلة: بوصلة ثابتة على اتجاه معلوم (رشيد، الجهاز متجه ١٠٠°).
  testWidgets('qibla page', (tester) async {
    size(tester);
    final controller = StreamController<CompassReading>();
    await tester.pumpWidget(host(QiblaPage(
      readings: controller.stream,
      city: const PrayerCity('رشيد', 31.4044, 30.4164),
      // تاريخ ثابت: الانحراف المغناطيسي بيتغيّر يوم بيوم، فبدون تثبيت
      // التاريخ الجولدن بيتغيّر معاه (اتقاس: ٢٨ بكسل).
      now: DateTime(2026, 12, 16),
    )));
    controller.add(const CompassReading(heading: 100, needsCalibration: false));
    await tester.pump();
    await tester.pump();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('qibla.png'));
    await controller.close();
  });

  // أسماء الله الحسنى: القائمة، وتفصيل أول اسم.
  testWidgets('asma allah list', (tester) async {
    size(tester);
    await tester.pumpWidget(host(const AsmaAllahPage()));
    await settle(tester, frames: 6);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('asma-allah.png'));
  });

  testWidgets('asma allah detail', (tester) async {
    size(tester);
    await tester.pumpWidget(host(const AsmaAllahPage()));
    await settle(tester, frames: 6);
    await tester.tap(find.byType(ListTile).first);
    // pump بمدة عشان انتقال الصفحة (تلاشي ٢٤٠ms) يخلص فعلًا؛ settle بتعمل
    // pump بلا مدة فالحركة ما بتتقدمش.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AsmaDetailPage), findsOneWidget);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('asma-detail.png'));
  });

  // مصحف بالتفسير: ورقة التفسير بنص حقيقي من المصدر (١:١ إلى ١:٣).
  testWidgets('tafsir sheet with real text', (tester) async {
    size(tester);
    final fixture =
        jsonDecode(File('test/fixtures/tafsir_sample.json').readAsStringSync())
            as Map<String, dynamic>;
    final client = MockClient((request) async {
      final parts = request.url.path.split('/');
      final key = '${parts[parts.length - 2]}:'
          '${parts.last.replaceAll('.json', '')}';
      final text = fixture[key] as String? ?? '';
      return http.Response.bytes(utf8.encode(jsonEncode({'text': text})), 200,
          headers: <String, String>{
            'content-type': 'application/json; charset=utf-8'
          });
    });
    await tester.pumpWidget(host(Scaffold(
      body: TafsirSheet(
        repository: TafsirRepository(client: client),
        verses: const <QuranVerse>[
          QuranVerse(
              surah: 1,
              ayah: 1,
              uthmani: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
              simple: 'بسم الله الرحمن الرحيم'),
          QuranVerse(
              surah: 1,
              ayah: 2,
              uthmani: 'ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ',
              simple: 'الحمد لله رب العالمين'),
        ],
      ),
    )));
    await settle(tester, frames: 12);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('tafsir-sheet.png'));
  });

  // مواقيت الصلاة والأذان (م٢).
  // ملاحظة: التاريخ هنا **١٠ ديسمبر ٢٠٢٦** عن قصد (ثابت للقطات)، فاللافتة
  // بتقول «١ رجب ١٤٤٨» وده صح ليومها. الرئيسية بتستخدم ساعة الجهاز الحقيقية،
  // فبتقول تاريخ النهاردة. الاتنين متغطيين باختبار
  // `test/prayer_times_hijri_banner_test.dart`.
  testWidgets('prayer times screen', (tester) async {
    size(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final settings = PrayerSettings();
    await settings.load();
    await settings.setEnabled(PrayerName.fajr, true);
    await settings.setEnabled(PrayerName.maghrib, true);
    await tester.pumpWidget(host(PrayerTimesPage(
      settings: settings,
      scheduler: AdhanScheduler(
          settings: settings,
          gateway: _ShotGateway(),
          // ١٦ ديسمبر ٢٠٢٦: كان ناقص، والجدولة بترمي `native != null`،
          // فالصفحة كانت بتقع على شاشة «تعذّر تجهيز المواقيت» والإطار
          // الذهبي بيصوّر حالة خطأ مش الشاشة.
          alarms: FakeAdhanAlarms()),
      // جدار القاهرة مش جدار الماكينة: على رانر UTC الرقم ده كان بيدي
      // ٦ ص قاهرة، والجولدن كان بيختلف ٣٣٩٤٨ بكسل على CI وصفر محليًا.
      now: tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 10, 4),
    )));
    await settle(tester, frames: 12);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('prayer-times.png'));
  });

  // إعادة تصميم الختمة: شاشة التقدم بختمة نشطة (٢٠٪ وسلسلة ٣ أيام).
  testWidgets('khatma progress screen', (tester) async {
    size(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final store = KhatmaRunsStore();
    await store.load();
    final start = DateTime(2026, 12, 8, 9);
    await store.start(totalDays: 30, now: start);
    for (var page = 1; page <= 80; page++) {
      await store.recordPageRead(page, now: start);
    }
    for (var page = 81; page <= 100; page++) {
      await store.recordPageRead(page, now: start.add(const Duration(days: 1)));
    }
    for (var page = 101; page <= 120; page++) {
      await store.recordPageRead(page, now: start.add(const Duration(days: 2)));
    }
    await tester.pumpWidget(host(KhatmaPage(
      store: store,
      now: start.add(const Duration(days: 2)),
    )));
    await settle(tester, frames: 10);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('khatma-progress.png'));
  });

  // بحث القارئ: نافذة الاختيار وفيها حقل بحث وقائمة بالقرّاء.
  testWidgets('reciter picker with search', (tester) async {
    size(tester);
    await tester.pumpWidget(host(Scaffold(
      body: ReciterPickerDialog(
        reciters: <Recitator>[
          Recitator(id: 1, name: 'AbdulBaset AbdulSamad', style: 'Mujawwad'),
          Recitator(id: 7, name: 'Mishari Rashid al-`Afasy', style: 'Murattal'),
          Recitator(id: 1102, name: 'Maher Al Muaiqly', style: 'Murattal'),
          Recitator(id: 1030, name: 'Saad Al Ghamdi', style: 'Murattal'),
          Recitator(id: 1005, name: 'Ahmad Al Ajmi', style: 'Murattal'),
          Recitator(id: 1020, name: 'Khalid Al Jalil', style: 'Murattal'),
        ],
        selectedId: 1102,
        onPick: (_) {},
      ),
    )));
    await settle(tester, frames: 8);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('reciter-picker.png'));
  });

  testWidgets('downloads page empty hint', (tester) async {
    size(tester);
    await tester.pumpWidget(host(const DownloadsPage()));
    await settle(tester, frames: 10);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('downloads-empty.png'));
  });

  // عيب ٤: أطول صفحة في المصحف (٥٥٢، ١٤٨٥ حرفًا) لازم تدخل كاملة.
  testWidgets('mushaf longest page 552', (tester) async {
    size(tester);
    await tester.pumpWidget(host(MushafPagesPage(
      mushaf: mushaf,
      pages: mushafPages,
      initialPage: 552,
    )));
    await tester.pump();
    await settle(tester, frames: 4);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('mushaf-page552-longest.png'));
  });

  // الأقسام الجديدة في ١.٠.٩ (طلب أحمد، ١١ ديسمبر ٢٠٢٦).
  testWidgets('hadith section', (tester) async {
    size(tester);
    await tester.pumpWidget(host(const HadithPage()));
    await settle(tester, frames: 12);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('hadith.png'));
  });

  testWidgets('radio section', (tester) async {
    size(tester);
    await tester.pumpWidget(host(const RadioPage()));
    await settle(tester, frames: 6);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('radio.png'));
  });

  testWidgets('videos section', (tester) async {
    size(tester);
    await tester.pumpWidget(host(const VideosPage()));
    await settle(tester, frames: 6);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('videos.png'));
  });

  // صور مراجعة ١.٠.٩: حالات كانت مكسورة واتصلحت.
  testWidgets('video error state', (tester) async {
    size(tester);
    VideoPlayerPlatform.instance = _FailingVideoPlatform();
    await tester.pumpWidget(host(const TilawaVideoPage(
      video: TilawaVideo(1, 'الفاتحة', 'https://example.invalid/1.mp4', 39),
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('video-error.png'));
  });

  testWidgets('video player layout', (tester) async {
    size(tester);
    VideoPlayerPlatform.instance = _FakeVideoPlatform();
    await tester.pumpWidget(host(const TilawaVideoPage(
      video: TilawaVideo(36, 'يس', 'https://example.invalid/36.mp4', 830),
    )));
    await tester.pumpAndSettle();
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('video-player.png'));
  });

  testWidgets('radio now playing bar', (tester) async {
    size(tester);
    final manager = GetIt.I<PageManager>();
    manager.currentMediaIdNotifier.value = 'radio:74';
    manager.playButtonNotifier.value = ButtonState.playing;
    await tester.pumpWidget(host(const RadioPage()));
    await settle(tester, frames: 6);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('radio-playing.png'));
    manager.currentMediaIdNotifier.value = '';
    manager.playButtonNotifier.value = ButtonState.paused;
  });

  // ===== صور مراجعة C (١١ ديسمبر ٢٠٢٦) — بتتكتب كملفات في /downloads/shots =====

  // C1: بحث الأسماء الحسنى بـ«الروف» بلا همزة لازم يرجّع «الرؤوف».
  testWidgets('C1 asma search alraoof', (tester) async {
    size(tester);
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: boundaryKey,
      child: host(const AsmaAllahPage()),
    ));
    await settle(tester, frames: 6);
    await tester.enterText(find.byType(TextField).first, 'الروف');
    await settle(tester, frames: 8);

    expect(find.text('الرؤوف'), findsWidgets,
        reason: 'بحث «الروف» لازم يلاقي «الرؤوف»');
    await writeShot(tester, boundaryKey, 'c1-asma-search-alraoof.png');
  });

  // C2: ذكر فيه مرجع آية «[الإخلاص: ١-٤]» — اتجاه النص والأقواس والأرقام.
  testWidgets('C2 adhkar ayah reference bidi', (tester) async {
    size(tester);
    final section = sections.firstWhere(
        (s) => s.items.any((i) => i.arabic.contains('[الإخلاص: ١-٤]')));
    final index =
        section.items.indexWhere((i) => i.arabic.contains('[الإخلاص: ١-٤]'));
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: boundaryKey,
      child: host(AzkarSectionPage(section: section)),
    ));
    await settle(tester, frames: 12);
    await tester.scrollUntilVisible(
      find.textContaining('[الإخلاص: ١-٤]', findRichText: true).first,
      260,
      maxScrolls: 60,
    );
    await settle(tester, frames: 6);
    expect(find.textContaining('[الإخلاص: ١-٤]', findRichText: true),
        findsWidgets);
    await writeShot(tester, boundaryKey, 'c2-adhkar-ayah-ref-$index.png');
  });

  // C4: المشغل أثناء تبديل المسار — أزرار السابق/التالي بقت مؤشرات تحميل.
  // صورة قريبة لأزرار النقل بحجم أكبر عشان المؤشر يبان واضح.
  testWidgets('C4 player switching indicator', (tester) async {
    size(tester);
    final pageManager = GetIt.instance<PageManager>();
    final handler = GetIt.instance<AudioHandler>() as FakeAudioHandler;
    pageManager.init();
    handler.mediaItem.add(const MediaItem(
      id: '001',
      title: 'Al-Fatihah',
      duration: Duration(minutes: 5),
      extras: {'arabicTitle': 'الفاتحة', 'url': 'https://x/001.mp3'},
    ));
    handler.playbackState.add(PlaybackState(
      playing: true,
      processingState: AudioProcessingState.ready,
      updatePosition: const Duration(minutes: 1, seconds: 23),
      // وقت ثابت: `DateTime.now()` هنا بيخلّي موضع التشغيل المحسوب
      // يتغيّر بالساعة الحقيقية — جولدن بيقرا الساعة.
      updateTime: DateTime(2026, 12, 16, 12),
      speed: 1.0,
    ));
    final provider = ViewShapeProvider();
    await provider.load();
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: boundaryKey,
      child: ChangeNotifierProvider<ViewShapeProvider>.value(
        value: provider,
        child: host(const Scaffold(body: FullCoverPlayer())),
      ),
    ));
    await settle(tester, frames: 6);
    pageManager.isSwitchingTrack.value = true;
    // المؤشر الدائري بيدور: نمسكه بعد شوية عشان قوسه يبان مش نقطة.
    await tester.pump(const Duration(milliseconds: 900));

    expect(find.byType(CircularProgressIndicator), findsWidgets,
        reason: 'أثناء التبديل لازم يبان مؤشر تحميل مكان زر السابق/التالي');
    for (final element in find.byType(CircularProgressIndicator).evaluate()) {
      final size = (element.renderObject! as RenderBox).size;
      debugPrint('SWITCH_INDICATOR_SIZE ${size.width}x${size.height}');
    }
    await writeShot(tester, boundaryKey, 'c4-player-switching.png');

    pageManager.isSwitchingTrack.value = false;
    await tester.pump(const Duration(milliseconds: 900));
    await writeShot(tester, boundaryKey, 'c4-player-normal.png');
    handler.playbackState
        .add(handler.playbackState.value.copyWith(playing: false));
    await tester.pump();
  });

  // شريط التنقل — الحاجة الوحيدة اللي أحمد اشتكى منها بالاسم.
  //
  // ١٦ ديسمبر ٢٠٢٦: المجموعة مكانت فيهاش ولا إطار للشريط، فكان حرّ في إنه
  // يتغيّر في صمت. الاتنين دول بيثبّتوا الشريط نفسه (٦٢dp · نصف قطر ٢٢ ·
  // خمسة تبويبات · حبّة على النشط وحده) على الثيم الافتراضي.
  testWidgets('شريط التنقل — المصحف نشط', (tester) async {
    size(tester);
    await tester.pumpWidget(host(const _NavHost(selected: TarteelTab.mushaf)));
    await settle(tester, frames: 6);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('nav-mushaf-active.png'));
  });

  testWidgets('شريط التنقل — المواقيت نشطة', (tester) async {
    size(tester);
    await tester
        .pumpWidget(host(const _NavHost(selected: TarteelTab.prayerTimes)));
    await settle(tester, frames: 6);
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('nav-prayer-times-active.png'));
  });

  // شاشة الإعدادات — السطح اللي المستخدم بيختار منه الثيم.
  //
  // ١٦ ديسمبر ٢٠٢٦: مكانت مثبَّتة في ولا جولدن. بتتعرض لوحدها (مش جوه القشرة):
  // الإطار بيثبّت الشكل، والشكل مش محتاج محرّك صوت.
  //
  // **حتمية:** أول محاولة اتصوّرت وطلعت صح بس فرقت ٢٠٦٤ بكسل (٠٫٠٧٠٪) بين
  // تشغيل لوحده ووسط المجموعة. السبب المرجّح أنيميشن لسه شغّال وقت الرسم،
  // فبنقفل التكات (`TickerMode`) وبنستقر بأنيميشن مقفول قبل التصوير.
  testWidgets('settings screen', (tester) async {
    size(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final ownHandler = !getIt.isRegistered<AudioHandler>();
    if (ownHandler) getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    final ownManager = !getIt.isRegistered<PageManager>();
    if (ownManager) {
      getIt.registerLazySingleton<PageManager>(() => _ShotPageManager());
    }
    final ownReminder = !getIt.isRegistered<ReminderSettings>();
    if (ownReminder) {
      getIt.registerLazySingleton<ReminderSettings>(() => ReminderSettings());
    }
    // ١٧ ديسمبر ٢٠٢٦: الهارنس كان بيصوّر شاشة الإعدادات **من غير** إعدادات
    // الأذان ولا سرعة التلاوة، فصفوف «أذان الفجر…العشاء» و«سرعة التلاوة»
    // مكانتش بتترسم أصلًا — والصورة كانت بتطلع خضرا وهي بتصوّر شاشة ناقصة.
    // الزرع بقيم حقيقية: أذان مفعّل لصلاة واحدة على الأقل، وسرعة مش الافتراضي.
    final ownPrayer = !getIt.isRegistered<PrayerSettings>();
    if (ownPrayer) {
      final PrayerSettings seeded = PrayerSettings();
      await seeded.load();
      await seeded.setEnabled(PrayerName.fajr, true);
      getIt.registerSingleton<PrayerSettings>(seeded);
    }
    final ownSpeed = !getIt.isRegistered<PlaybackSpeedSettings>();
    if (ownSpeed) {
      final PlaybackSpeedSettings seeded = PlaybackSpeedSettings();
      await seeded.load();
      await seeded.choose(PlaybackSpeed.x15);
      getIt.registerSingleton<PlaybackSpeedSettings>(seeded);
    }
    addTearDown(() {
      if (ownSpeed && getIt.isRegistered<PlaybackSpeedSettings>()) {
        getIt.unregister<PlaybackSpeedSettings>();
      }
      if (ownPrayer && getIt.isRegistered<PrayerSettings>()) {
        getIt.unregister<PrayerSettings>();
      }
      if (ownReminder && getIt.isRegistered<ReminderSettings>()) {
        getIt.unregister<ReminderSettings>();
      }
      if (ownManager && getIt.isRegistered<PageManager>()) {
        getIt.unregister<PageManager>();
      }
      if (ownHandler && getIt.isRegistered<AudioHandler>()) {
        getIt.unregister<AudioHandler>();
      }
    });

    await tester.pumpWidget(host(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      // الإعدادات جوه القشرة بتبقى بودي شاشة ليها Material، فبنلفّها هنا
      // بنفس الشيء بدل ما نعدّل الصفحة عشان تست.
      child: RepaintBoundary(
        key: _settingsKey,
        child: TickerMode(
            enabled: false,
            child: Scaffold(
              body: SettingsPage(
                translationsLoader: () async => <TranslationMeta>[
                  TranslationMeta(
                    key: 'en_saheeh',
                    title: 'Saheeh International',
                    publisher: 'Noor International Center',
                    version: '1.1.2',
                    direction: 'ltr',
                    language: 'en',
                    source: 'quranenc',
                    surahs: 114,
                    ayat: 6236,
                  ),
                ],
              ),
            )),
      ),
    )));
    await settle(tester, frames: 30);
    await tester.pump(const Duration(seconds: 1));
    // قيمة صف «الترجمة» بتتحمّل من بيانات الحزمة بشكل غير متزامن، فأول ما
    // تتحل بتبقى «الإنجليزية». من غير الانتظار ده الإطار بيتغيّر ٢٠٦٤ بكسل
    // (٠٫٠٧٠٪) حسب توقيت التشغيل — والصورة كانت بتصوّر «بتتحمّل…».
    // ٦٠ إطار حد أقصى، وبعدها التست بيفشل بدل ما يصوّر حالة تحميل.
    var waited = 0;
    while (
        find.textContaining('بتتحمّل').evaluate().isNotEmpty && waited < 60) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      waited++;
    }
    expect(find.textContaining('بتتحمّل'), findsNothing,
        reason: 'شاشة الإعدادات لسه بتقول «بتتحمّل…» بعد $waited إطار — '
            'الإطار الذهبي كان هيصوّر حالة تحميل مش الشاشة');

    // **بوابة قبل الصورة:** الستة كلهم لازم يكونوا موجودين كعقد semantics.
    // من غير البوابة دي، الصورة تطلع خضرا وهي شاشة ناقصة — وده اللي حصل.
    for (final String row in _settingsGoldenRows) {
      // صفوف الأذان بتكتب `Semantics(label: 'أذان الفجر')` بالظبط، وصف
      // السرعة بيكتب `'<label>، <value>'` — فالبحث بالبداية مش بالمساواة.
      expect(
        find.bySemanticsLabel(RegExp('^${RegExp.escape(row)}')),
        findsOneWidget,
        reason: 'الصف «$row» مش على الشاشة — الصورة كانت هتصوّر إعدادات ناقصة',
      );
    }

    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('settings.png'));
  });

  // ١٧ ديسمبر ٢٠٢٦: قبل/بعد لبانر «الأذان مش هيرنّ في وقته» على نفس الشاشة
  // ونفس الثيم. «قبل» بيعيد إنتاج الـSnackBar القديم بنفس النص وألوانه
  // الافتراضية (inverseSurface = كريمي)، و«بعد» هو الكارت الجديد في التخطيط.
  testWidgets('banner before — SnackBar على الرئيسية', (tester) async {
    size(tester);
    final provider = ViewShapeProvider();
    await provider.load();
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: provider,
      child: host(Scaffold(
          body: SurahsPage(
        surahIconKey: GlobalKey(),
        surahs: [
          Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة'),
          Surah(id: 2, title: 'Al-Baqarah', arabicTitle: 'البقرة'),
          Surah(id: 3, title: 'Aal-Imran', arabicTitle: 'آل عمران'),
        ],
        isFavoritesPage: false,
        isListView: true,
        now: DateTime(2026, 12, 16, 9),
      ))),
    ));
    await settle(tester, frames: 25);
    ScaffoldMessenger.of(tester.element(find.byType(SurahsPage)))
        .showSnackBar(const SnackBar(
          content: Text('الأذان مش هيرنّ في وقته.'),
          duration: Duration(seconds: 60),
          action: SnackBarAction(
              label: 'اسمح بالمنبّهات الدقيقة', onPressed: _shotNoop),
        ));
    // الـSnackBar بيتحرّك بـticker، و`settle` بيبمب من غير مدة فمش بيقدّم
    // الأنيميشن — من غير السطرين دول اللقطة بتطلع والبانر لسه بره الشاشة.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await settle(tester, frames: 6);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('banner-before.png'));
  });

  testWidgets('banner after — كارت في التخطيط على الرئيسية', (tester) async {
    size(tester);
    // الجولدن بيختبر تصميم الكارت (ألوان، تباعد، ترتيب)، مش الكوبي.
    // نص ثابت = تغيير الكوبي ما يكسرش صورة التصميم.
    AdhanExactBanner.debugMessageOverride = 'الأذان مش هيرنّ في وقته.';
    addTearDown(() => AdhanExactBanner.debugMessageOverride = null);
    final provider = ViewShapeProvider();
    await provider.load();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (GetIt.instance.isRegistered<PrayerSettings>()) {
      GetIt.instance.unregister<PrayerSettings>();
    }
    final prayer = PrayerSettings();
    await prayer.load();
    await prayer.setEnabled(PrayerName.fajr, true);
    GetIt.instance.registerSingleton<PrayerSettings>(prayer);
    if (GetIt.instance.isRegistered<NotificationGateway>()) {
      GetIt.instance.unregister<NotificationGateway>();
    }
    GetIt.instance
        .registerSingleton<NotificationGateway>(_ShotDeniedGateway());
    addTearDown(() {
      if (GetIt.instance.isRegistered<PrayerSettings>()) {
        GetIt.instance.unregister<PrayerSettings>();
      }
      if (GetIt.instance.isRegistered<NotificationGateway>()) {
        GetIt.instance.unregister<NotificationGateway>();
      }
    });
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: provider,
      child: host(Scaffold(
          body: SurahsPage(
        surahIconKey: GlobalKey(),
        surahs: [
          Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة'),
          Surah(id: 2, title: 'Al-Baqarah', arabicTitle: 'البقرة'),
          Surah(id: 3, title: 'Aal-Imran', arabicTitle: 'آل عمران'),
        ],
        isFavoritesPage: false,
        isListView: true,
        now: DateTime(2026, 12, 16, 9),
      ))),
    ));
    await settle(tester, frames: 25);
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('banner-after.png'));
  });

}

/// الصفوف الستة اللي جولدن الإعدادات لازم يشوفهم — الأذان لكل صلاة + سرعة
/// التلاوة. الأسماء هي نفس `Semantics.label` اللي الصفحة بتكتبه.
const List<String> _settingsGoldenRows = <String>[
  'أذان الفجر',
  'أذان الظهر',
  'أذان العصر',
  'أذان المغرب',
  'أذان العشاء',
  'سرعة التلاوة',
];

class _FakeVideoPlatform extends VideoPlayerPlatform {
  @override
  Future<void> init() async {}
  @override
  Future<int?> create(DataSource dataSource) async => 1;
  @override
  Stream<VideoEvent> videoEventsFor(int playerId) =>
      Stream<VideoEvent>.fromIterable(<VideoEvent>[
        VideoEvent(
          eventType: VideoEventType.initialized,
          duration: const Duration(minutes: 13),
          size: const Size(1280, 720),
        ),
      ]);
  @override
  Future<void> dispose(int playerId) async {}
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> play(int playerId) async {}
  @override
  Future<void> pause(int playerId) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async {}
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
  @override
  Widget buildView(int playerId) => const ColoredBox(color: Colors.black87);
}

class _FailingVideoPlatform extends VideoPlayerPlatform {
  @override
  Future<void> init() async {}
  @override
  Future<int?> create(DataSource dataSource) async =>
      throw StateError('offline');
  @override
  Stream<VideoEvent> videoEventsFor(int playerId) =>
      const Stream<VideoEvent>.empty();
  @override
  Future<void> dispose(int playerId) async {}
  @override
  Widget buildView(int playerId) => const SizedBox.shrink();
}

class _ShotGateway implements NotificationGateway {
  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<bool> requestExactAlarmsPermission() async => true;

  @override
  Future<void> scheduleDaily({
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {}

  @override
  Future<void> scheduleWeekly({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    Set<int> weekdays = const <int>{},
  }) async {}

  @override
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {}
  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAll() async {}
}

/// الشريط لوحده على خلفية الصفحة، بنفس هندسة §٢٠.
class _NavHost extends StatelessWidget {
  const _NavHost({required this.selected});

  /// ١٧ ديسمبر ٢٠٢٦: كان `int` — وبعد ما التبويبات بقت خمسة واتزحزحت،
  /// جولدن اسمه «المواقيت نشطة» بقى بيصوّر **المفضلة** وهو أخضر. الهارنس
  /// بيفهرس بأرقام مش بتبويبات، فبيسجّل غلطة بدل ما يفشل. بقى `TarteelTab`.
  final TarteelTab selected;

  @override
  Widget build(BuildContext context) {
    final items = tarteelNavItems(AppLocalizations.of(context));
    final index = items.indexWhere((TarteelNavItem e) => e.tab == selected);
    assert(index >= 0, 'التبويب ${selected.name} مش في الشريط');
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: const SizedBox.expand(),
      bottomNavigationBar: TarteelBottomNav(
        selectedIndex: index,
        items: items,
        onSelected: (_) {},
      ),
    );
  }
}

/// نسخة اختبارية لا تُشغّل مستمعات مشغّل الصوت (تحتاج قنوات منصة حقيقية).
class _ShotPageManager extends PageManager {
  @override
  void init() {}
}

void _shotNoop() {}

/// بوابة إذن «منبّهات دقيقة» مرفوضة — الحالة اللي أحمد هيشوفها أول تشغيل.
class _ShotDeniedGateway extends _ShotGateway {
  @override
  Future<bool> canScheduleExact() async => false;

  @override
  Future<bool> requestExactAlarmsPermission() async => false;
}
