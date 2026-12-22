import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

import 'package:quran_fi/services/ayah_audio.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/shared_prefs.dart';
import 'package:quran_fi/services/verse_player.dart';
import 'package:quran_fi/services/word_audio.dart';
import 'package:quran_fi/services/word_timings.dart';

/// مالك مشغّل الآية-آية: **واحد على مستوى التطبيق، مش واحد لكل صفحة**.
///
/// **العيب اللي اتولد منه (١٦ ديسمبر ٢٠٢٦):** `VersePlayer` كان بيتعمل جوه
/// `State` الصفحة، و`dispose` الصفحة كان بينادي `player.dispose()`. يعني:
/// المستخدم بيضبط «تكرار الآية ٣ مرات»، يقفل الشاشة أو يخرج من الصفحة،
/// فيطلع مشغّل جديد مفيهوش تكرار — والتحكم في الإشعار مش عارف المشغّل ده
/// أصلًا. زرار في قائمة بيرجع لأصله أول ما تسيب الشاشة = واجهة فاضية.
///
/// **المعيار (مش الشكل):** «تكرار ٣» + قفل الشاشة = الآية ٣ مرات وبعدها
/// سكوت، مش مرة ولا أربع؛ وأزرار الإشعار بتتحكم في **نفس** التشغيل ده؛
/// وفتح الشاشة تاني بيلاقي نفس الآية ونفس عدد التكرار.
class VersePlayerService {
  VersePlayerService({AudioHandler? handler, VersePlayer? player})
      : _handler = handler ?? getIt<AudioHandler>() {
    this.player = player ??
        VersePlayer(
          handler: _handler,
          resolveUrl: _resolveAyahUrl,
          resolveWords: (surah, ayah) =>
              fetchAyahWords(surah: surah, ayah: ayah),
          resolveTimings: _resolveWordTimings,
        );
  }

  final AudioHandler _handler;

  /// المشغّل الوحيد. الصفحات بتقرا منه وبتضيف مستمعاتها، ومحدش بيعمله
  /// `dispose` غير التطبيق نفسه.
  late final VersePlayer player;

  /// تكرار الآية الجارية: 0 = من غير تكرار، -1 = بلا نهاية.
  ///
  /// العدد عايش في الخدمة، فبقاؤه بعد قفل الشاشة أو الخروج من الصفحة هو
  /// السلوك المقصود مش صدفة.
  int get repeatTimes => player.repeatTimes;

  /// نفس الرقم كإشارة: الكارت بيسمعها ويعيد رسم نفسه بدل إعادة بناء الصفحة.
  ValueListenable<int> get repeatTimesListenable => player.repeatTimesNotifier;

  void setRepeat(int times) => player.setRepeat(times);

  /// القارئ المختار بيحدد رابط الآية وتوقيتات كلماتها.
  static Future<Uri?> _resolveAyahUrl(int surah, int ayah) async {
    final reciterId = await SharedPrefs.getDefaultRecitator() ?? 92;
    return fetchAyahAudioUrl(
      recitationId: reciterId,
      surah: surah,
      ayah: ayah,
    );
  }

  static Future<List<VerseWordTiming>> _resolveWordTimings(
      int surah, int ayah) async {
    final reciterId = await SharedPrefs.getDefaultRecitator() ?? 92;
    return fetchVerseWordTimings(
      reciterId: reciterId,
      surah: surah,
      ayah: ayah,
    );
  }
}
