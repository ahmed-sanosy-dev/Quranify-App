// ignore_for_file: deprecated_member_use
/// مصدر محتوى التنزيل (FR-25 وFR-33).
///
/// المسار الحقيقي والمستخدم في التطبيق هو `Mp3QuranSource`
/// (`lib/services/mp3quran_source.dart`): بينزّل من `cdn.mp3quran.net` بعد ما
/// يقرا فهرس القراء من `mp3quran.net/api/v3/reciters`. **مفيش أي بيانات
/// اعتماد ولا مفتاح** في المسار ده، وmp3quran معلنة إن كل حقوقها متاحة
/// للجميع (انظر `docs/asset-register.md`).
///
/// تصحيح توثيق (١١ ديسمبر ٢٠٢٦): الفقرة القديمة هنا كانت بتقول إن Content Sync
/// من Quran Foundation هو المسار الوحيد المسموح، وده ضلّل مراجعًا خارجيًا
/// لدرجة إنه افتكر إن التنزيل بيرمي «غير متاح» في البناء المنشور. الكلاس اللي
/// كان بيعمل كده (`ContentSyncSource`) كان كودًا ميتًا غير مسجّل في أي مكان،
/// واتشال.
library;

/// تقدم تنزيل واحد.
class DownloadProgress {
  const DownloadProgress({
    required this.receivedBytes,
    required this.totalBytes,
    this.done = false,
    this.error,
  });

  final int receivedBytes;
  final int totalBytes;
  final bool done;
  final String? error;

  double? get fraction =>
      totalBytes > 0 ? (receivedBytes / totalBytes).clamp(0.0, 1.0) : null;
}

/// ما يحتاجه التنزيل من مصدر المحتوى.
abstract class DownloadSource {
  /// يبدأ تنزيل مورد سورة/قارئ ويعيد مجرى تقدّم ينتهي بحالة نهائية.
  Stream<DownloadProgress> start(
      {required int surahId, required int reciterId});

  /// يوقف التنزيل ويحذف أي أثر جزئي (يُستدعى عند الإلغاء).
  Future<void> cancel({required int surahId, required int reciterId});
}

/// مصدر يقدر يقول مكان الملف المنزَّل على الجهاز، عشان التشغيل يقرأ منه
/// بدل الشبكة لما السورة تكون منزّلة.
abstract class LocalFileDownloadSource implements DownloadSource {
  /// مسار الملف المنزَّل، أو null لو مش موجود.
  Future<String?> localPathFor({required int surahId, required int reciterId});
}

/// خطأ يُعرض للمستخدم بالعربية بدل استثناء خام.
class DownloadUnavailable implements Exception {
  const DownloadUnavailable(this.message);
  final String message;

  @override
  String toString() => message;
}

