import 'package:quran_fi/consts/mp3quran_reciters.dart';
import 'package:quran_fi/services/api.dart';
import 'package:quran_fi/services/audio_endpoints.dart';
import 'package:quran_fi/services/mp3quran_source.dart';

/// FR-39: طبقة مصدر التلاوة، منفصلة عن واجهة المشغّل.
///
/// أي مصدر جديد (محلي أو API آخر) يُنفّذ هذه الواجهة ويُسجّل في
/// service_locator، ولا تُلمس واجهة المشغّل.
abstract class TilawaSource {
  Future<String> urlFor({required int reciterId, required int surahNumber});
}

/// المصدر الحالي: api.quran.com، مع استثناء واحد لياسر الدوسري الذي يُقرأ
/// من mp3quran.net لأن api.quran.com ما زال يعيد رابطًا غير صالح له.
class QuranComTilawaSource implements TilawaSource {
  const QuranComTilawaSource();

  static const int _yasserAlDosariId = 92;

  @override
  Future<String> urlFor({required int reciterId, required int surahNumber}) {
    // تجاوز الهارنس: سيرفر محلي على 10.0.2.2 بدل الشبكة (١٩ ديسمبر ٢٠٢٦).
    if (AudioEndpoints.hasOverride) {
      return Future.value(AudioEndpoints.surahUrl(surahNumber));
    }
    // قرّاء mp3quran الإضافيون: الخادم معروف مقدمًا، بلا نداء فهرس.
    final server = mp3quranServerFor(reciterId);
    if (server != null) {
      return Future.value(Mp3QuranSource.urlFor(server, surahNumber));
    }
    if (reciterId == _yasserAlDosariId) {
      final padded = surahNumber.toString().padLeft(3, "0");
      return Future.value("https://server11.mp3quran.net/yasser/$padded.mp3");
    }
    return getRecitionUrl(reciterId, surahNumber);
  }
}
