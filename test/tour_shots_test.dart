// صور كارت الجولة على شاشة ٣٩٠×٨٤٤ — قبل «فهمت» وبعده.
//
// دي صور من هارنس الاختبار مش من جهاز: بتتحفظ في /tmp/review. بتترسم بخطوط
// التطبيق نفسها ومن بيانات التطبيق نفسها (السور من PageManager)، عشان
// المراجعة البصرية تبان زي الشاشة، مش زي تخطيط فاضي.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/notifications/notification_gateway_stub.dart';
import 'package:quran_fi/services/reminder_scheduler.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

/// خط أيقونات Material من SDK فلاتر نفسه — من غيره الأيقونات بتطلع مربعات
/// في صور الهارنس (مش عيب في التطبيق، عيب في بيئة الصورة).
Future<void> loadIconFont() async {
  final root = Platform.environment['FLUTTER_ROOT'] ??
      (Platform.resolvedExecutable.contains('flutter')
          ? File(Platform.resolvedExecutable).parent.parent.parent.path
          : '');
  final candidates = <String>[
    if (root.isNotEmpty)
      '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ...globSync(),
  ];
  for (final path in candidates) {
    if (!File(path).existsSync()) continue;
    final loader = FontLoader('MaterialIcons');
    loader.addFont(
        Future.value(ByteData.view(File(path).readAsBytesSync().buffer)));
    await loader.load();
    return;
  }
}

List<String> globSync() {
  final home = Platform.environment['HOME'] ?? '';
  return [
    '$home/dev/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ];
}

Future<void> loadAppFonts() async {
  const families = {
    'IBMPlexSansArabic': [
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
    ],
    'Amiri': ['assets/fonts/Amiri-Regular.ttf', 'assets/fonts/Amiri-Bold.ttf'],
    'ReemKufi': [
      'assets/fonts/ReemKufi-Regular.ttf',
      'assets/fonts/ReemKufi-Medium.ttf',
      'assets/fonts/ReemKufi-Bold.ttf',
    ],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      final bytes = File(path).readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

void main() {
  const shotKey = Key('shot');

  Future<void> capture(WidgetTester tester, String name) async {
    final exception = tester.takeException();
    if (exception != null) fail('$name: استثناء أثناء الرسم: $exception');
    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(shotKey));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      final dir = Directory('/tmp/review');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      File('${dir.path}/$name.png')
          .writeAsBytesSync(Uint8List.view(data.buffer));
    });
  }

  testWidgets('كارت الجولة: قبل «فهمت» وبعده', (tester) async {
    await tester.runAsync(loadAppFonts);
    await tester.runAsync(loadIconFont);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'isFirstTime': true,
    });
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => PageManager());
    if (getIt.isRegistered<ReminderSettings>()) {
      getIt.unregister<ReminderSettings>();
    }
    getIt.registerSingleton<ReminderSettings>(ReminderSettings());
    if (getIt.isRegistered<ReminderScheduler>()) {
      getIt.unregister<ReminderScheduler>();
    }
    getIt.registerSingleton<ReminderScheduler>(ReminderScheduler(
      settings: getIt<ReminderSettings>(),
      gateway: NoopNotificationGateway(),
    ));

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(RepaintBoundary(
      key: shotKey,
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
        ],
        child: const MyApp(),
      ),
    ));
    for (var i = 0; i < 14; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 300));

    await capture(tester, 'tour-card-before');

    await tester.tap(find.text('فهمت'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();

    await capture(tester, 'tour-card-after');
  });
}
