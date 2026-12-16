// تدقيق تباين النص على كل سطح ولكل ثيم — أرقام مش انطباع.
//
// القاعدة (WCAG 2.1 AA): أي نص تحت ١٨px محتاج ٤٫٥:١ على الأقل.
// الفحص بيقرا اللون الفعلي لكل `Text` من شجرة الويدجت (الستايل بعد الدمج مع
// `DefaultTextStyle`)، وبياخد الخلفية من أقرب حاوية مصمتة فوقه، ويحسب
// النسبة. الناتج بيتكتب في `/tmp/contrast_report.md` كجدول.
import 'dart:io';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/pages/downloads_page.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';

import 'helpers/fake_audio_handler.dart';

import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SilentSource implements DownloadSource {
  @override
  Stream<DownloadProgress> start({
    required int surahId,
    required int reciterId,
  }) =>
      const Stream<DownloadProgress>.empty();

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {}
}

class _NoInitPageManager extends PageManager {
  @override
  void init() {}
}

/// صف واحد في التقرير.
class ContrastRow {
  ContrastRow({
    required this.surface,
    required this.theme,
    required this.text,
    required this.fg,
    required this.bg,
    required this.size,
  });

  final String surface;
  final String theme;
  final String text;
  final Color fg;
  final Color bg;
  final double size;

  /// نسبة التباين بمعادلة WCAG 2.1.
  double get ratio {
    final l1 = _luminance(fg);
    final l2 = _luminance(bg);
    final hi = l1 > l2 ? l1 : l2;
    final lo = l1 > l2 ? l2 : l1;
    return (hi + 0.05) / (lo + 0.05);
  }

  /// الحد المطلوب: ٤٫٥ تحت ١٨px، و٣:١ من ١٨px وطالع (سطر واحد سميك).
  double get required => size >= 18 ? 3.0 : 4.5;

  bool get pass => ratio >= required;

  static double _luminance(Color c) {
    double ch(double v) => v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
  }

  static String _hex(Color c) {
    int b(double v) => (v * 255).round().clamp(0, 255);
    return '#${b(c.r).toRadixString(16).padLeft(2, '0')}'
        '${b(c.g).toRadixString(16).padLeft(2, '0')}'
        '${b(c.b).toRadixString(16).padLeft(2, '0')}';
  }

  String get hexFg => _hex(fg);

  String get hexBg => _hex(bg);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final rows = <ContrastRow>[];

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (!getIt.isRegistered<AudioHandler>()) {
      getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    }
    if (!getIt.isRegistered<PageManager>()) {
      getIt.registerLazySingleton<PageManager>(() => _NoInitPageManager());
    }
    if (!getIt.isRegistered<ReminderSettings>()) {
      getIt.registerSingleton<ReminderSettings>(ReminderSettings());
    }
    if (!getIt.isRegistered<DownloadManager>()) {
      getIt.registerSingleton<DownloadManager>(
          DownloadManager(source: _SilentSource(), isSupported: false));
    }
  });

  tearDownAll(() {
    rows.sort((a, b) => a.ratio.compareTo(b.ratio));
    final buffer = StringBuffer()
      ..writeln('# تباين النص — كل سطح، كل ثيم')
      ..writeln()
      ..writeln('| السطح | الثيم | النص | fg | bg | الحجم | النسبة | النتيجة |')
      ..writeln('|---|---|---|---|---|---|---|---|');
    for (final r in rows) {
      buffer.writeln('| ${r.surface} | ${r.theme} | ${r.text} | ${r.hexFg} | '
          '${r.hexBg} | ${r.size.toStringAsFixed(1)} | '
          '${r.ratio.toStringAsFixed(2)} | ${r.pass ? '✅' : '❌'} |');
    }
    final fails = rows.where((r) => !r.pass).length;
    buffer
      ..writeln()
      ..writeln('المجموع: ${rows.length} نص تحت ١٨px، فيهم $fails فاشل.');
    File('/tmp/contrast_report.md').writeAsStringSync(buffer.toString());
    debugPrint('CONTRAST rows=${rows.length} fails=$fails');
  });

  final surfaces = <String, Widget Function()>{
    'الإعدادات': () => const Scaffold(body: SettingsPage()),
    'الأذكار': () => const AzkarPage(),
    'التنزيلات': () => const DownloadsPage(),
    'الختمة': () => const KhatmaPage(),
    'مواقيت الصلاة': () => PrayerTimesPage(
          settings: PrayerSettings(),
          now: DateTime(2026, 12, 16, 12),
        ),
  };

  for (final theme in kTarteelThemeSet) {
    for (final entry in surfaces.entries) {
      testWidgets('${entry.key} — ${theme.nameAr}', (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ar'),
            theme: buildTarteelTheme(
              palette: theme.palette,
              brightness: theme.brightness,
            ),
            home: entry.value(),
          ),
        ));
        for (var i = 0; i < 20; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)));
          await tester.pump();
        }

        collect(tester, entry.key, theme.nameAr, theme.palette, rows);
      });
    }
  }
}

/// بيلف على كل `Text` في الشجرة ويحسب تباينه.
void collect(
  WidgetTester tester,
  String surface,
  String themeName,
  TarteelPalette palette,
  List<ContrastRow> out,
) {
  final seen = <String>{};
  for (final element in tester.allElements) {
    final widget = element.widget;
    if (widget is! Text) continue;
    final data = widget.data;
    if (data == null || data.trim().isEmpty) continue;

    final style = DefaultTextStyle.of(element).style.merge(widget.style);
    final color = style.color;
    final size = style.fontSize;
    if (color == null || size == null) continue;
    if (size >= 18) continue;

    final render = element.renderObject;
    if (render == null || !render.attached) continue;
    final box = render.paintBounds;
    if (box.isEmpty) continue;

    final bg = _backgroundOf(element) ?? palette.background;
    // النص الشفاف بيتحسب بعد التركيب على الخلفية.
    final fg = color.a >= 1 ? color : Color.alphaBlend(color, bg);

    final key =
        '$surface|$themeName|$data|${fg.toARGB32()}|${bg.toARGB32()}|$size';
    if (!seen.add(key)) continue;

    out.add(ContrastRow(
      surface: surface,
      theme: themeName,
      text: data.length > 28 ? '${data.substring(0, 28)}…' : data,
      fg: fg,
      bg: bg,
      size: size,
    ));
  }
}

/// أقرب خلفية مصمتة فوق العنصر.
Color? _backgroundOf(Element element) {
  Color? found;
  element.visitAncestorElements((ancestor) {
    final w = ancestor.widget;
    if (w is Container) {
      if (w.color != null && w.color!.a >= 1) {
        found = w.color;
        return false;
      }
      final d = w.decoration;
      if (d is BoxDecoration &&
          d.gradient == null &&
          d.color != null &&
          d.color!.a >= 1) {
        found = d.color;
        return false;
      }
    } else if (w is ColoredBox) {
      if (w.color.a >= 1) {
        found = w.color;
        return false;
      }
    } else if (w is Material) {
      if (w.color != null && w.color!.a >= 1) {
        found = w.color;
        return false;
      }
    } else if (w is DecoratedBox) {
      final d = w.decoration;
      if (d is BoxDecoration &&
          d.gradient == null &&
          d.color != null &&
          d.color!.a >= 1) {
        found = d.color;
        return false;
      }
    }
    return true;
  });
  return found;
}
