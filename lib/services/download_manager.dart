// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:quran_fi/consts/surahs.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// حالة مهمة تنزيل واحدة (FR-25).
enum DownloadStatus { queued, running, paused, done, failed }

/// مهمة تنزيل سورة لقارئ معيّن.
class DownloadTask {
  DownloadTask({
    required this.surahId,
    required this.reciterId,
    this.status = DownloadStatus.queued,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.error,
  });

  final int surahId;
  final int reciterId;
  DownloadStatus status;
  int receivedBytes;
  int totalBytes;
  String? error;

  bool get isFinished => status == DownloadStatus.done;
  bool get isActive =>
      status == DownloadStatus.running || status == DownloadStatus.queued;

  /// نسبة التقدم 0..1 أو null حين لا يُعرف الحجم الكلي بعد.
  double? get fraction =>
      totalBytes > 0 ? (receivedBytes / totalBytes).clamp(0.0, 1.0) : null;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'surahId': surahId,
        'reciterId': reciterId,
        'status': status.name,
        'receivedBytes': receivedBytes,
        'totalBytes': totalBytes,
        if (error != null) 'error': error,
      };

  static DownloadTask fromJson(Map<String, dynamic> json) => DownloadTask(
        surahId: json['surahId'] as int,
        reciterId: json['reciterId'] as int,
        status: DownloadStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => DownloadStatus.queued,
        ),
        receivedBytes: (json['receivedBytes'] as int?) ?? 0,
        totalBytes: (json['totalBytes'] as int?) ?? 0,
        error: json['error'] as String?,
      );
}

/// يدير قائمة التنزيلات: طابور، تقدّم، إيقاف/استئناف، إلغاء، حذف جماعي.
///
/// التنزيل للجوال فقط: على الويب لا يوجد مخزن تطبيق خاص، فالواجهة تعرض
/// ملاحظة بدل أزرار لا تعمل. حالة واحدة تعمل في كل مرة حتى لا تزاحم
/// الشبكة التشغيل.
class DownloadManager extends ChangeNotifier {
  DownloadManager({
    required DownloadSource source,
    Future<SharedPreferences> Function()? prefs,
    bool? isSupported,
    NotificationShower? notifications,
  })  : _source = source,
        _prefs = prefs ?? SharedPreferences.getInstance,
        _isSupportedOverride = isSupported,
        _notifications = notifications;

  static const String prefsKey = 'downloads';

  /// علامة إن تنزيلات النسخة القديمة اتمسحت. بتتكتب بعد نجاح المسح بس.
  static const String migrationFlagKey = 'downloads_migrated_v2';

  final DownloadSource _source;
  final Future<SharedPreferences> Function() _prefs;
  final bool? _isSupportedOverride;

  /// إشعار «خلص التنزيل» — اختياري: الويب ومنصة بدون إشعارات بيمروا من غير.
  final NotificationShower? _notifications;

  final List<DownloadTask> _tasks = <DownloadTask>[];
  StreamSubscription<DownloadProgress>? _subscription;
  int? _runningSurahId;

  /// التنزيل متاح على أندرويد فقط.
  bool get isSupported =>
      _isSupportedOverride ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  List<DownloadTask> get tasks => List<DownloadTask>.unmodifiable(_tasks);

  DownloadTask? get runningTask {
    for (final task in _tasks) {
      if (task.status == DownloadStatus.running) return task;
    }
    return null;
  }

  /// مسح تنزيلات النسخة القديمة مرة واحدة بعد التحديث.
  ///
  /// قبل ١٢ ديسمبر ٢٠٢٦ كان التنزيل بياخد رابطه من فهرس mp3quran، و١١ قارئ
  /// كانوا بينزّلوا صوت قارئ تاني. الملفات دي لسه على القرص بنفس مسار
  /// التشغيل، فبنمسحها كلها (الأولوية للضمان، مش لتوفير المساحة). العلامة
  /// ما تتكتبش لو المسح فشل، فبيتعاود في التشغيل اللي بعده.
  Future<void> migrateLegacyDownloads() async {
    final source = _source;
    if (source is! LegacyDownloadPurger) return;
    final purger = source as LegacyDownloadPurger;
    final prefs = await _prefs();
    if (prefs.getBool(migrationFlagKey) ?? false) return;
    final purged = await purger.purgeLegacyDownloads();
    if (!purged) return;
    await prefs.setBool(migrationFlagKey, true);
  }

  /// يقرأ المهام المحفوظة. أي مهمة كانت تعمل وقت الإغلاق تعود للطابور.
  Future<void> load() async {
    final prefs = await _prefs();
    final raw = prefs.getStringList(prefsKey) ?? const <String>[];
    _tasks
      ..clear()
      ..addAll(
        raw.map((item) {
          final task = DownloadTask.fromJson(
            jsonDecode(item) as Map<String, dynamic>,
          );
          if (task.status == DownloadStatus.running) {
            task.status = DownloadStatus.queued;
          }
          return task;
        }),
      );
    notifyListeners();
    unawaited(_pump());
  }

  @override
  void dispose() {
    // R2: من غير كده اشتراك تنزيل شغّال بيكمل بعد dispose ويحاول
    // notifyListeners على مدير متمسوح.
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    super.dispose();
  }

  /// الأزواج (قارئ:سورة) اللي ملفها موجود على القرص بحجم > ٠.
  final Set<String> _onDisk = <String>{};

  static String _diskKey(int surahId, int reciterId) => '$reciterId:$surahId';

  /// «منزّلة» بحكم الملف على القرص — قراءة متزامنة عشان الواجهة ما تحتاجش
  /// FutureBuilder ولا setState مع كل رسم.
  bool isDownloadedSync(int surahId, int reciterId) {
    final source = _source;
    if (source is LocalFileDownloadSource) {
      final path = (source as LocalFileDownloadSource)
          .cachedPathFor(surahId: surahId, reciterId: reciterId);
      if (path != null && path.isNotEmpty) {
        final file = File(path);
        try {
          // ملف صفر بايت (أو متمسوح من مدير ملفات أندرويد) مش «منزّل».
          return file.existsSync() && file.lengthSync() > 0;
        } on FileSystemException {
          return false;
        }
      }
    }
    return _onDisk.contains(_diskKey(surahId, reciterId));
  }

  /// بيقرا حقيقة القرص لكل مهمة منزّلة، ويحدّث الحالة المتزامنة.
  ///
  /// بيتنادى بعد load() (بداية التشغيل) وبعد أي تغيير في المهام — يعني لو
  /// المستخدم مسح الملف من مدير ملفات أندرويد، الحالة بتتصحّح عند الفتح.
  Future<void> refreshDiskState() async {
    final source = _source;
    if (source is! LocalFileDownloadSource) return;
    final local = source as LocalFileDownloadSource;
    final next = <String>{};
    for (final task in _tasks) {
      if (task.status != DownloadStatus.done) continue;
      try {
        final path = await local.localPathFor(
          surahId: task.surahId,
          reciterId: task.reciterId,
        );
        if (path == null || path.isEmpty) continue;
        final file = File(path);
        if (!await file.exists()) continue;
        if (await file.length() <= 0) continue;
        next.add(_diskKey(task.surahId, task.reciterId));
      } on Exception {
        continue;
      }
    }
    _onDisk
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  /// الملف موجود على القرص فعلًا؟ — من غير أي اعتماد على قائمة المهام.
  ///
  /// R2 (١٢ ديسمبر ٢٠٢٦): زر التنزيل كان بيستنتج «منزّلة» من وجود مهمة
  /// بحالة `done` في `tasks`. لكن المهام بتتبني من التخزين عند التشغيل وقد
  /// تكون اتمسحت، والفلتر بيراعي `reciterId` الحالي — فسورة منزّلة كان الزر
  /// بيعرضها «تنزيل السورة». الحقيقة هي الملف على القرص.
  Future<bool> isDownloadedOnDisk({
    required int surahId,
    required int reciterId,
  }) async {
    final source = _source;
    if (source is! LocalFileDownloadSource) return false;
    final local = source as LocalFileDownloadSource;
    try {
      final path = await local.localPathFor(
        surahId: surahId,
        reciterId: reciterId,
      );
      if (path == null || path.isEmpty) return false;
      // ملف صفر بايت (أو اتمسح من مدير ملفات أندرويد) مش «منزّل».
      final file = File(path);
      if (!await file.exists()) return false;
      return await file.length() > 0;
    } on Exception {
      return false;
    }
  }

  /// بيمسح ملف السورة من القرص. بيرجّع false لو المسح فشل.
  ///
  /// متزامن عن قصد: ملف واحد صغير، والنداء جاي أصلًا من دالة async — والنسخة
  /// المتزامنة بتخلّي الحذف قابل للاختبار جوه اختبارات الويدجت كمان.
  bool _deleteLocalFile(int surahId, int reciterId) {
    final source = _source;
    if (source is! LocalFileDownloadSource) return true;
    final path = (source as LocalFileDownloadSource)
        .cachedPathFor(surahId: surahId, reciterId: reciterId);
    if (path == null || path.isEmpty) return true;
    try {
      final file = File(path);
      if (file.existsSync()) file.deleteSync();
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// مسار النسخة المنزَّلة من السورة لو خلص تنزيلها، أو null.
  ///
  /// ده اللي بيخلّي التنزيل مفيد فعلًا: التشغيل بيقرأ الملف المحلي بدل
  /// الشبكة لما يكون موجود (ت٣).
  Future<String?> localPathFor(int surahId, int reciterId) async {
    final source = _source;
    if (source is! LocalFileDownloadSource) return null;
    final task = _tasks.firstWhere(
      (t) =>
          t.surahId == surahId &&
          t.reciterId == reciterId &&
          t.status == DownloadStatus.done,
      orElse: () => DownloadTask(surahId: -1, reciterId: -1),
    );
    if (task.surahId < 0) return null;
    try {
      final path =
          await source.localPathFor(surahId: surahId, reciterId: reciterId);
      if (path == null || path.isEmpty) return null;
      final file = File(path);
      // R6: المهمة ممكن تفضل `done` والملف متمسوح أو ناقص. التحقق بيتم لما
      // يكون الحجم المتوقع معروف (تنزيل حقيقي بيسجل totalBytes من الرد).
      if (task.totalBytes > 0) {
        if (!await file.exists()) {
          _markMissing(task, 'الملف مش موجود على الجهاز');
          return null;
        }
        final size = await file.length();
        if (size < task.totalBytes * 0.98) {
          _markMissing(task, 'الملف ناقص على الجهاز');
          return null;
        }
      }
      return path;
    } on Exception {
      return null;
    }
  }

  /// ملف التنزيل مش سليم: بنرجّع المهمة لحالة فشل بسبب واضح، وبنسمح
  /// بإعادة تنزيلها من غير ما المستخدم يدوس X الأول.
  void _markMissing(DownloadTask task, String reason) {
    task
      ..status = DownloadStatus.failed
      ..error = reason
      ..receivedBytes = 0;
    notifyListeners();
    unawaited(_save());
  }

  /// هل السورة دي منزّلة خلاص لنفس القارئ؟
  bool isDownloaded(int surahId, int reciterId) => _tasks.any((t) =>
      t.surahId == surahId &&
      t.reciterId == reciterId &&
      t.status == DownloadStatus.done);

  /// يضيف سورة للطابور، ولا يكرّر مهمة قائمة لنفس السورة والقارئ.
  Future<void> enqueue({required int surahId, required int reciterId}) async {
    // R6: مهمة فاشلة (زي ملف اتمسح من الجهاز) ما تمنعش إعادة التنزيل.
    final exists = _tasks.any(
      (t) =>
          t.surahId == surahId &&
          t.reciterId == reciterId &&
          t.status != DownloadStatus.failed,
    );
    if (exists) return;
    _tasks.removeWhere((t) =>
        t.surahId == surahId &&
        t.reciterId == reciterId &&
        t.status == DownloadStatus.failed);
    _tasks.add(DownloadTask(surahId: surahId, reciterId: reciterId));
    notifyListeners();
    await _save();
    await _pump();
  }

  /// يوقف المهمة الجارية ويحفظ ما نزل منها لاستئنافه.
  Future<void> pause(DownloadTask task) async {
    if (task.status != DownloadStatus.running) return;
    final subscription = _subscription;
    _subscription = null;
    _runningSurahId = null;
    if (subscription != null) unawaited(subscription.cancel());
    task.status = DownloadStatus.paused;
    notifyListeners();
    await _save();
    await _pump();
  }

  /// يستأنف مهمة موقوفة أو يعيد محاولة مهمة فاشلة.
  Future<void> resume(DownloadTask task) async {
    if (task.status != DownloadStatus.paused &&
        task.status != DownloadStatus.failed) {
      return;
    }
    task
      ..status = DownloadStatus.queued
      ..error = null;
    notifyListeners();
    await _save();
    await _pump();
  }

  /// يلغي المهمة ويمسح أثرها الجزئي.
  Future<void> cancel(DownloadTask task) async {
    // ترتيب مهم: علامة الإلغاء عند المصدر الأول، وبعدها إلغاء الاشتراك.
    // العكس كان بيخلّي الملف الناقص يفضل على الجهاز لأن المصدر بيشوف علامة
    // الإلغاء وقت التنظيف في finally.
    try {
      await _source.cancel(surahId: task.surahId, reciterId: task.reciterId);
    } on DownloadUnavailable {
      // لا أثر جزئي لمسحه.
    }
    if (task.status == DownloadStatus.running) {
      // مش بنستنى `cancel()` بيرجع: المولّد ممكن يفضل معلّق على الشبكة،
      // والمصدر خلاص قفل المقبض ومسح الملف فوق.
      final subscription = _subscription;
      _subscription = null;
      _runningSurahId = null;
      if (subscription != null) unawaited(subscription.cancel());
    }
    // R2 (١٢ ديسمبر ٢٠٢٦): الحذف لازم يمسح الملف كمان، مش السجل بس. قبل كده
    // الملف كان يفضل على القرص، والزر يفضل «التنزيلات» بعلامة صح للأبد،
    // والمستخدم ما يقدرش ينزّل تاني (شكوى أحمد على test3).
    final deleted = _deleteLocalFile(task.surahId, task.reciterId);
    if (!deleted) {
      task
        ..status = DownloadStatus.failed
        ..error = 'تعذّر مسح الملف من الجهاز';
      notifyListeners();
      await _save();
      return;
    }
    _tasks.remove(task);
    _onDisk.remove(_diskKey(task.surahId, task.reciterId));
    notifyListeners();
    await _save();
    await _pump();
  }

  /// يحذف كل التنزيلات (FR-33).
  Future<void> deleteAll() async {
    await _subscription?.cancel();
    _subscription = null;
    _runningSurahId = null;
    final snapshot = List<DownloadTask>.of(_tasks);
    _tasks.clear();
    _onDisk.clear();
    notifyListeners();
    await _save();
    for (final task in snapshot) {
      try {
        await _source.cancel(surahId: task.surahId, reciterId: task.reciterId);
      } on DownloadUnavailable {
        // لا أثر جزئي لمسحه.
      }
      // R2: ومسح الملف نفسه، مش السجل بس.
      _deleteLocalFile(task.surahId, task.reciterId);
    }
  }

  /// مفتاح بناء لقطات الشاشة: `--dart-define=TARTEEL_DEMO_DOWNLOADS=true`.
  /// البناء العادي false، فالدالة لا تفعل شيئًا.
  static const bool demoSeedEnabled =
      bool.fromEnvironment('TARTEEL_DEMO_DOWNLOADS');

  /// يزرع مهام عرض للقطات الشاشة فقط، ومقفول على مفتاح البناء أعلاه.
  void seedDemoTasks() {
    if (!demoSeedEnabled) return;
    seedDemoTasksForTest();
  }

  /// يزرع نفس المهام في الاختبارات.
  @visibleForTesting
  void seedDemoTasksForTest() {
    _tasks.addAll(<DownloadTask>[
      DownloadTask(
        surahId: 1,
        reciterId: 7,
        status: DownloadStatus.done,
        receivedBytes: 1200,
        totalBytes: 1200,
      ),
      DownloadTask(
        surahId: 2,
        reciterId: 7,
        status: DownloadStatus.running,
        receivedBytes: 640,
        totalBytes: 1600,
      ),
      DownloadTask(
        surahId: 3,
        reciterId: 7,
        status: DownloadStatus.paused,
        receivedBytes: 300,
        totalBytes: 1500,
      ),
      DownloadTask(surahId: 4, reciterId: 7),
      DownloadTask(
        surahId: 5,
        reciterId: 7,
        status: DownloadStatus.failed,
        error: 'انقطع الاتصال أثناء التنزيل',
      ),
    ]);
    notifyListeners();
  }

  Future<void> _pump() async {
    if (!isSupported || _runningSurahId != null) return;
    DownloadTask? next;
    for (final task in _tasks) {
      if (task.status == DownloadStatus.queued) {
        next = task;
        break;
      }
    }
    if (next == null) return;

    next.status = DownloadStatus.running;
    _runningSurahId = next.surahId;
    notifyListeners();

    final task = next;
    try {
      _subscription = _source
          .start(surahId: task.surahId, reciterId: task.reciterId)
          .listen(
        (progress) {
          task
            ..receivedBytes = progress.receivedBytes
            ..totalBytes = progress.totalBytes;
          if (progress.error != null) {
            task
              ..status = DownloadStatus.failed
              ..error = arabicDownloadError(progress.error!);
          } else if (progress.done) {
            task.status = DownloadStatus.done;
          }
          notifyListeners();
        },
        onError: (Object error) {
          task
            ..status = DownloadStatus.failed
            ..error = arabicDownloadError(error);
          _finishRun(task);
        },
        onDone: () {
          if (task.status == DownloadStatus.running) {
            task.status = DownloadStatus.done;
          }
          _finishRun(task);
        },
        cancelOnError: true,
      );
    } on DownloadUnavailable catch (error) {
      task
        ..status = DownloadStatus.failed
        ..error = error.message;
      _finishRun(task);
    }
  }

  void _finishRun(DownloadTask task) {
    _subscription = null;
    _runningSurahId = null;
    // إشعار «خلص التنزيل» لحظة النجاح بس: مرة واحدة لكل سورة.
    if (task.status == DownloadStatus.done) {
      unawaited(_notifyFinished(task));
    }
    notifyListeners();
    unawaited(_save());
    unawaited(refreshDiskState());
    unawaited(_pump());
  }

  /// إشعار فوري إن السورة خلصت، باسمها.
  ///
  /// فشل الإشعار ما يخسّرش التنزيل: الملف على القرص خلاص، والإشعار مش جزء من
  /// نجاح المهمة.
  Future<void> _notifyFinished(DownloadTask task) async {
    final shower = _notifications;
    if (shower == null) return;
    try {
      await shower.show(
        id: kDownloadNotificationBaseId + task.surahId,
        title: 'خلص تنزيل سورة ${surahArabicName(task.surahId)}',
        body: 'السورة جاهزة للسماع من غير إنترنت.',
      );
    } catch (_) {
      // الإشعار مش جزء من نجاح التنزيل.
    }
  }

  Future<void> _save() async {
    final prefs = await _prefs();
    await prefs.setStringList(
      prefsKey,
      _tasks.map((task) => jsonEncode(task.toJson())).toList(),
    );
  }
}

/// رسالة خطأ عربية للمستخدم بدل نص الاستثناء الخام.
///
/// قبل كده كانت شاشة التنزيلات بتعرض «SocketException: Connection reset by
/// peer…» لمستخدم عربي، وده مش رسالة ولا بيدي خطوة يعملها.
String arabicDownloadError(Object error) {
  if (error is DownloadUnavailable) return error.message;
  final text = error.toString();
  if (text.contains('SocketException') ||
      text.contains('ClientException') ||
      text.contains('Connection') ||
      text.contains('Handshake') ||
      text.contains('Failed host lookup')) {
    return 'انقطع الاتصال أثناء التنزيل. اتأكد من الشبكة وابدأ التنزيل تاني.';
  }
  if (text.contains('ENOSPC') || text.contains('No space left')) {
    return 'مفيش مساحة كفاية على الجهاز. امسح تنزيل قديم وجرّب تاني.';
  }
  return 'تعذّر إكمال التنزيل. جرّب تاني.';
}
