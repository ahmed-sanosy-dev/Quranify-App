import 'dart:async';

import 'package:get_it/get_it.dart';
import 'package:audio_service/audio_service.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:quran_fi/services/mp3quran_source.dart';
import 'package:quran_fi/services/listening_progress.dart';
import 'package:quran_fi/services/playlist_repository.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/playback_speed.dart';
import 'package:quran_fi/services/adhan_alarms.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/reminder_plan.dart';
import 'package:quran_fi/services/reminder_planner.dart';
import 'package:quran_fi/services/reminder_scheduler.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/tasbih_state.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'audio_handler.dart';
import 'package:quran_fi/services/verse_player_service.dart';
import 'package:quran_fi/services/tab_bridge.dart';

GetIt getIt = GetIt.instance;

Future<void> setupServiceLocator({AudioHandler? audioHandler}) async {
  getIt.registerSingleton<AudioHandler>(
      audioHandler ?? await initAudioService());
  // services
  getIt.registerLazySingleton<PlaylistRepository>(() => DemoPlaylist());
  getIt.registerLazySingleton<TilawaSource>(() => const QuranComTilawaSource());

  // بوابة الإشعارات قبل مدير التنزيل: التنزيل بياخدها عشان يعرض إشعار
  // «خلص التنزيل»، والمسجّل كان بعد مدير التنزيل فالنداء كان هيقع.
  getIt.registerLazySingleton<NotificationGateway>(createNotificationGateway);
  // مشغّل الآية-آية واحد للتطبيق كله: تكرار الآية يعيش بعد قفل الشاشة،
  // وأزرار الإشعار تتحكم في نفس المشغّل.
  getIt.registerLazySingleton<VersePlayerService>(() => VersePlayerService());
  getIt.registerLazySingleton<TarteelTabBridge>(() => TarteelTabBridge());

  getIt.registerLazySingleton<DownloadManager>(() {
    final gateway = getIt<NotificationGateway>();
    return DownloadManager(
      source: Mp3QuranSource(
        directory: getApplicationDocumentsDirectory,
        // R2 (١٢ ديسمبر ٢٠٢٦): نفس مصدر الاستماع. قبل كده التنزيل كان
        // بيخمّن خادم mp3quran من رقم القارئ، ورقم ٧ مثلًا (العفاسي عند
        // quran.com) كان بيرجّع أحمد سعود — يعني تسمع قارئ وتنزّل تاني.
        urlResolver: (reciterId, surahId) => getIt<TilawaSource>()
            .urlFor(reciterId: reciterId, surahNumber: surahId),
      ),
      // إشعار «خلص التنزيل» على نفس قناة التذكيرات، ومش موجود على الويب.
      notifications:
          gateway is NotificationShower ? gateway as NotificationShower : null,
    );
  });

  // هجرة تنزيلات النسخة القديمة: مرة واحدة، بلا حجب لأول frame.
  unawaited(getIt<DownloadManager>().migrateLegacyDownloads());

  getIt.registerLazySingleton<TasbihState>(() => TasbihState());
  getIt.registerLazySingleton<ListeningProgressStore>(
      () => ListeningProgressStore());
  getIt.registerLazySingleton<ReminderSettings>(() => ReminderSettings());
  getIt.registerLazySingleton<KhatmaRunsStore>(() => KhatmaRunsStore());
  getIt.registerLazySingleton<PrayerSettings>(() => PrayerSettings());
  // عيب (١٥ ديسمبر ٢٠٢٦، قياس المحاكي): `AdhanScheduler` كان بيتعمل من غير
  // `alarms`، فكل `alarms?.schedule(...)` كان no-op. يعني منبّه أندرويد الأصلي
  // **عمره ما اتجدول**، وخدمة الأذان عمرها ما اشتغلت، واللي كان بيرنّ هو صوت
  // قناة الإشعار. الحل: تمرير `AdhanAlarms` هنا، واختبار بيفشل لو رجع null.
  getIt.registerLazySingleton<AdhanAlarms>(() => AdhanAlarms());
  getIt.registerLazySingleton<AdhanScheduler>(
    () => AdhanScheduler(
      settings: getIt<PrayerSettings>(),
      gateway: getIt<NotificationGateway>(),
      alarms: getIt<AdhanAlarms>(),
    ),
  );
  getIt.registerLazySingleton<ReminderPlan>(() => ReminderPlan());
  getIt.registerLazySingleton<ReminderPlanner>(
    () => ReminderPlanner(
      plan: getIt<ReminderPlan>(),
      gateway: getIt<NotificationGateway>(),
    ),
  );
  getIt.registerLazySingleton<ReminderScheduler>(
    () => ReminderScheduler(
      settings: getIt<ReminderSettings>(),
      gateway: getIt<NotificationGateway>(),
    ),
  );

  getIt.registerLazySingleton<PlaybackSpeedSettings>(
      () => PlaybackSpeedSettings());

  // page state
  getIt.registerLazySingleton<PageManager>(() => PageManager());
}
