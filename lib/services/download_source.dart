// ignore_for_file: deprecated_member_use
/// مصدر محتوى التنزيل (FR-25 وFR-33).
///
/// التنزيل مسموح فقط عبر Content Sync الموثّق من Quran Foundation:
/// `https://apis.quran.foundation/content/api/v4/resources/sync`
/// (البديل prelive: `https://apis-prelive.quran.foundation/content/api/v4`).
/// الشروط الملزمة: المستخدم هو من يطلب التنزيل، والملفات في مخزن التطبيق
/// الخاص وغير متاحة لتطبيقات أخرى، وتتحدّث وتُحذف مع Content Sync، مع إسناد
/// Quran Foundation والقارئ.
///
/// النداء يحتاج ترويسَتَي `x-client-id` و`x-auth-token` من Developer Console،
/// ولذلك لا يُخزَّن أي مفتاح في الكود ولا في المستودع: القيم تُقرأ وقت التشغيل
/// من بيئة البناء (`--dart-define`) أو من الخزنة، ولو غابت يفشل المصدر برسالة
/// واضحة بدل سلوك صامت.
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

/// مصدر Content Sync. لا يبنى أي تنزيل من ردود الـAPI العادية: المستندات
/// تنص على أن Content Sync هو المسار الوحيد المسموح لنسخة أوفلاين.
class ContentSyncSource implements DownloadSource {
  const ContentSyncSource({
    this.clientId = const String.fromEnvironment('QF_CLIENT_ID'),
    this.authToken = const String.fromEnvironment('QF_AUTH_TOKEN'),
  });

  final String clientId;
  final String authToken;

  static const String productionBase =
      'https://apis.quran.foundation/content/api/v4';

  bool get hasCredentials => clientId.isNotEmpty && authToken.isNotEmpty;

  @override
  Stream<DownloadProgress> start(
      {required int surahId, required int reciterId}) {
    if (!hasCredentials) {
      throw const DownloadUnavailable(
        'تنزيل التلاوات يحتاج بيانات اعتماد Quran Foundation '
        '(x-client-id وx-auth-token). لم تُضبط في هذا البناء.',
      );
    }
    throw const DownloadUnavailable(
      'مسار Content Sync لم يُوصَل بعد ببيانات الاعتماد.',
    );
  }

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {}
}
