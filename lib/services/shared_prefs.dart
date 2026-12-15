import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPrefs {
  static Future<SharedPreferences> getInstance() async {
    return await SharedPreferences.getInstance();
  }

  static Future initialize() async {
    final prefs = await getInstance();
    prefs.setInt("recitator", 7);
    prefs.setBool("isDarkTheme", true);
    prefs.setStringList("favorites", []);
    prefs.setStringList("recentlyPlayed", []);
  }

  static Future<void> setDefaultRecitator(int recitatorId) async {
    final prefs = await getInstance();
    prefs.setInt("recitator", recitatorId);
  }

  /// Returns saved default recitators id
  static Future<int?> getDefaultRecitator() async {
    final prefs = await getInstance();
    return prefs.getInt("recitator");
  }

  static Future<void> setIsDarkMode(bool isDarkMode) async {
    final prefs = await getInstance();
    prefs.setBool("isDarkTheme", isDarkMode);
  }

  static Future<bool?> getIsDarkMode() async {
    final prefs = await getInstance();
    return prefs.getBool("isDarkTheme");
  }

  /// معرّف الثيم المختار (١٥ ديسمبر ٢٠٢٦). null = الافتراضي.
  static Future<void> setThemeId(String id) async {
    final prefs = await getInstance();
    prefs.setString("themeId", id);
  }

  static Future<String?> getThemeId() async {
    final prefs = await getInstance();
    return prefs.getString("themeId");
  }

  /// السبحة الرقمية (FR-29): عدّاد وهدف ودورات.
  static Future<void> setTasbih({
    required int count,
    required int target,
    required int cycles,
    int dhikrIndex = 0,
  }) async {
    final prefs = await getInstance();
    prefs.setInt("tasbihCount", count);
    prefs.setInt("tasbihTarget", target);
    prefs.setInt("tasbihCycles", cycles);
    prefs.setInt("tasbihDhikr", dhikrIndex);
  }

  static Future<TasbihSaved?> getTasbih() async {
    final prefs = await getInstance();
    final count = prefs.getInt("tasbihCount");
    final target = prefs.getInt("tasbihTarget");
    if (count == null || target == null) return null;
    return TasbihSaved(
      count: count,
      target: target,
      cycles: prefs.getInt("tasbihCycles") ?? 0,
      dhikrIndex: prefs.getInt("tasbihDhikr") ?? 0,
    );
  }

  /// تذكير الورد (FR-31): الساعة والدقيقة والتفعيل.
  static Future<void> setReminder({
    required int hour,
    required int minute,
    required bool enabled,
  }) async {
    final prefs = await getInstance();
    prefs.setInt("reminderHour", hour);
    prefs.setInt("reminderMinute", minute);
    prefs.setBool("reminderEnabled", enabled);
  }

  static Future<ReminderSaved?> getReminder() async {
    final prefs = await getInstance();
    final hour = prefs.getInt("reminderHour");
    final minute = prefs.getInt("reminderMinute");
    if (hour == null || minute == null) return null;
    return ReminderSaved(
      hour: hour,
      minute: minute,
      enabled: prefs.getBool("reminderEnabled") ?? false,
    );
  }

  static Future<void> setFavorites(List<Surah> favorites) async {
    final prefs = await getInstance();

    // List with the ids of the favorite surahs as Strings
    final favoriteIds = favorites
        .map(
          (surah) => surah.id.toString(),
        )
        .toList();

    prefs.setStringList("favorites", favoriteIds);
  }

  static Future<List<Surah>> getFavorites() async {
    final prefs = await getInstance();
    final pageManager = getIt<PageManager>();
    final favoriteIds = prefs.getStringList("favorites");

    if (favoriteIds != null) {
      return favoriteIds
          .map((id) => pageManager.surahs[int.parse(id) - 1])
          .toList();
    } else {
      return [];
    }
  }

  static Future<void> setRecentlyPlayed(List<Surah> recentlyPlayed) async {
    final prefs = await getInstance();

    // List with the ids of the recently played surahs as Strings
    final recentlyPlayedIds = recentlyPlayed
        .map(
          (surah) => surah.id.toString(),
        )
        .toList();

    prefs.setStringList("recentlyPlayed", recentlyPlayedIds);
  }

  static Future<List<Surah>> getRecentlyPlayed() async {
    final prefs = await getInstance();
    final pageManager = getIt<PageManager>();
    final recentlyPlayedIds = prefs.getStringList("recentlyPlayed");

    if (recentlyPlayedIds != null) {
      return recentlyPlayedIds
          .map((id) => pageManager.surahs[int.parse(id) - 1])
          .toList();
    } else {
      return [];
    }
  }

  /// Shared prefs variable that returns true if the user is opening the app for the first time
  /// crucial for the app onboarding tutorial
  static Future<void> setIsFirstTime(bool isFirstTime) async {
    final prefs = await getInstance();
    prefs.setBool("isFirstTime", isFirstTime);
  }

  static Future<bool> getIsFirstTime() async {
    final prefs = await getInstance();
    return prefs.getBool("isFirstTime") ?? true;
  }

  /// موضع الاستماع المحفوظ لكل سورة بالمللي ثانية (FR-18).
  static Future<void> setSurahPosition(int surahId, int milliseconds) async {
    final prefs = await getInstance();
    prefs.setInt("position_$surahId", milliseconds);
  }

  static Future<int> getSurahPosition(int surahId) async {
    final prefs = await getInstance();
    return prefs.getInt("position_$surahId") ?? 0;
  }

  static Future<void> clearSurahPosition(int surahId) async {
    final prefs = await getInstance();
    prefs.remove("position_$surahId");
  }

  /// موافقة المستخدم على تشغيل صوت الطبيعة (FR-15).
  static Future<void> setSoundConsent(bool consented) async {
    final prefs = await getInstance();
    prefs.setBool("soundConsent", consented);
  }

  static Future<bool> getSoundConsent() async {
    final prefs = await getInstance();
    return prefs.getBool("soundConsent") ?? false;
  }

  /// شكل قائمة السور المختار (FR-36). القيمة اسم [SurahListShape].
  static Future<void> setSurahListShape(String name) async {
    final prefs = await getInstance();
    prefs.setString("surahListShape", name);
  }

  static Future<String?> getSurahListShape() async {
    final prefs = await getInstance();
    return prefs.getString("surahListShape");
  }

  /// شكل المشغّل المختار (FR-36). القيمة اسم [PlayerShape].
  static Future<void> setPlayerShape(String name) async {
    final prefs = await getInstance();
    prefs.setString("playerShape", name);
  }

  static Future<String?> getPlayerShape() async {
    final prefs = await getInstance();
    return prefs.getString("playerShape");
  }

  /// متابعة السورة اللي بعدها لما السورة تخلص (أحمد، ١٠ ديسمبر ٢٠٢٦).
  /// الافتراضي مفعّلة، وأول مرة تُقرأ من غير مفتاح ترجع true.
  static Future<void> setAutoNext(bool value) async {
    final prefs = await getInstance();
    prefs.setBool("autoNext", value);
  }

  static Future<bool> getAutoNext() async {
    final prefs = await getInstance();
    return prefs.getBool("autoNext") ?? true;
  }
}

/// القيم المحفوظة للسبحة.
class TasbihSaved {
  const TasbihSaved({
    required this.count,
    required this.target,
    required this.cycles,
    this.dhikrIndex = 0,
  });

  final int count;
  final int target;
  final int cycles;
  final int dhikrIndex;
}

/// القيم المحفوظة لتذكير الورد.
class ReminderSaved {
  const ReminderSaved({
    required this.hour,
    required this.minute,
    required this.enabled,
  });

  final int hour;
  final int minute;
  final bool enabled;
}
