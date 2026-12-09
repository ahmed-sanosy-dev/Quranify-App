import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations_ar.dart';
import 'package:audio_service/audio_service.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'helpers/fake_audio_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final Surah fatihah = Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة');
  final Surah baqarah = Surah(id: 2, title: 'Al-Baqarah', arabicTitle: 'البقرة');
  final Surah ikhlas = Surah(id: 112, title: 'Al-Ikhlas', arabicTitle: 'الإخلاص');

  late FakeAudioHandler handler;
  late PageManager pageManager;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) {
      getIt.unregister<AudioHandler>();
    }
    getIt.registerSingleton<AudioHandler>(handler);
    pageManager = PageManager();
    // القارئ ٩٢ مساره ثابت بلا شبكة، فلا يحتاج الاختبار اتصالًا.
    pageManager.currentRecitator.value =
        Recitator(id: 92, name: 'ياسر الدوسري');
  });

  group('منطق قائمة التشغيل', () {
    test('إضافة سورة تضعها في القائمة بمعرّف ثلاثي', () async {
      final alreadyThere = await pageManager.add(fatihah);
      expect(alreadyThere, isFalse);
      expect(handler.queue.value.length, 1);
      expect(handler.queue.value.first.id, '001');
    });

    test('إضافة نفس السورة مرتين لا تكرّرها', () async {
      await pageManager.add(fatihah);
      final alreadyThere = await pageManager.add(fatihah);
      expect(alreadyThere, isTrue);
      expect(handler.queue.value.length, 1);
    });

    test('الحذف يشيل السورة المطلوبة فقط', () async {
      await pageManager.add(fatihah);
      await pageManager.add(baqarah);
      await pageManager.add(ikhlas);

      await pageManager.remove(baqarah);

      expect(handler.queue.value.map((item) => item.id).toList(),
          <String>['001', '112']);
    });

    test('الترتيب الجديد ينقل العنصر للمكان المطلوب', () async {
      await pageManager.add(fatihah);
      await pageManager.add(baqarah);
      await pageManager.add(ikhlas);

      // النقل من الأول للآخر: ReorderableListView يمرّر newIndex بعد الحذف.
      await pageManager.move(0, 2);

      expect(handler.commands, contains('move'));
      expect(handler.queue.value.map((item) => item.id).toList(),
          <String>['002', '001', '112']);
    });

    test('تفريغ القائمة يمسح كل شيء', () async {
      await pageManager.add(fatihah);
      await pageManager.removeAll();
      expect(pageManager.playlistNotifier.value, isEmpty);
      expect(pageManager.currentSongTitleNotifier.value, '');
    });
  });

  group('نصوص التبويبات عربية', () {
    test('كل تبويب له نص عربي غير فارغ وغير لاتيني', () {
      final l10n = AppLocalizationsAr();
      final labels = <String>[
        l10n.allSurahs,
        l10n.recentlyPlayed,
        l10n.defaultReciter,
        l10n.darkMode,
        l10n.shareApp,
        l10n.aboutApp,
        l10n.listShapeLabel,
        l10n.playerShapeLabel,
      ];
      for (final label in labels) {
        expect(label.trim(), isNotEmpty);
        expect(RegExp(r'[A-Za-z]').hasMatch(label), isFalse,
            reason: 'نص عربي متوقع، وُجد: $label');
      }
    });
  });
}
