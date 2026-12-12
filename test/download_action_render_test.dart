// R2 (١٢ ديسمبر ٢٠٢٦): زر «تنزيل السورة» في شاشة المشغّل — هل بيترسم ولا لأ؟
//
// _DownloadAction بيرجع SizedBox.shrink() في ٣ حالات: DownloadManager مش
// مسجّل، isSupported=false، أو مفيش سورة حالية. الاختبار ده يحسم الحالة
// العادية (سورة شغالة + مدير مسجّل + منصة مدعومة) من غير محاكي.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/surah_page.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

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

void main() {
  late FakeAudioHandler handler;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    final pageManager = PageManager();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.currentRecitator.value =
        Recitator(id: 7, name: 'مشاري راشد العفاسي');
    pageManager.init();
    if (getIt.isRegistered<DownloadManager>()) {
      getIt.unregister<DownloadManager>();
    }
    final manager = DownloadManager(source: _SilentSource(), isSupported: true);
    getIt.registerSingleton<DownloadManager>(manager);
    addTearDown(manager.dispose);
  });

  Future<void> pump(WidgetTester tester) async {
    // سطح بمقاس تليفون حقيقي (١٠٨٠×٢٣٤٠). السطح الافتراضي ٨٠٠×٦٠٠ بيخلّي
    // عمود شاشة المشغّل يطفح ٥١٩ بكسل، فالاختبار كان بيسقط حسب ترتيب الملفات.
    // سطح واسع وثابت: خط الاختبار (Ahem) أعرض من الخط الحقيقي، فالسطح
    // الافتراضي ٨٠٠×٦٠٠ كان بيخلّي العمود يطفح ٥١٩ بكسل، والاختبار كان
    // بيسقط أو يعدّي حسب ترتيب تشغيل الملفات.
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: ViewShapeProvider(),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: const SurahPage(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('سورة شغالة + مدير تنزيل مدعوم → زر «تنزيل السورة» موجود',
      (tester) async {
    handler.mediaItem.add(const MediaItem(id: '001', title: 'الفاتحة'));
    await pump(tester);
    expect(find.byTooltip('تنزيل السورة'), findsOneWidget,
        reason: 'ده المدخل الوحيد للتنزيل في التطبيق كله');
  });

  testWidgets('مفيش سورة حالية → الزر مش موجود', (tester) async {
    await pump(tester);
    expect(find.byTooltip('تنزيل السورة'), findsNothing);
  });

  testWidgets('مدير التنزيل مش مدعوم → الزر مش موجود', (tester) async {
    handler.mediaItem.add(const MediaItem(id: '001', title: 'الفاتحة'));
    if (getIt.isRegistered<DownloadManager>()) {
      getIt.unregister<DownloadManager>();
    }
    final manager =
        DownloadManager(source: _SilentSource(), isSupported: false);
    getIt.registerSingleton<DownloadManager>(manager);
    addTearDown(manager.dispose);
    await pump(tester);
    expect(find.byTooltip('تنزيل السورة'), findsNothing);
  });
}
