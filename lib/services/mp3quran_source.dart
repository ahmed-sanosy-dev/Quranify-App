import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:quran_fi/consts/mp3quran_reciters.dart';
import 'package:quran_fi/services/download_source.dart';

/// مصدر التنزيل من mp3quran.net (FR-25 وFR-33).
///
/// قرار مالك المشروع (١٠ ديسمبر ٢٠٢٦): لا Quran Foundation ولا مفاتيح حساب.
/// المصدر هو mp3quran.net مباشرة، بلا أي ترويسة مصادقة:
/// - فهرس القراء: `https://www.mp3quran.net/api/v3/reciters?language=ar`
///   ويعطي لكل قارئ `server` مثل `https://cdn.mp3quran.net/audio/<اسم>/r1/`.
/// - ملف السورة: `<server><رقم السورة بثلاثة أرقام>.mp3`.
///
/// النداء الحقيقي المقيس في ١٠ ديسمبر ٢٠٢٦: سورة الإخلاص (١١٢) للقارئ مشاري
/// العفاسي = 301 إلى cdn.mp3quran.net ثم 200، `audio/mpeg`، 354,155 بايت،
/// وأول بايتات الملف `ID3` (ملف MP3 صحيح).
///
/// هذا الملف لا يعتمد على Flutter: يمكن تشغيله بسكربت Dart للتحقق الحقيقي
/// (`tool/verify_mp3quran.dart`).
class Mp3QuranSource implements LocalFileDownloadSource {
  Mp3QuranSource({
    http.Client? client,
    Future<Directory> Function()? directory,
  })  : _client = client ?? http.Client(),
        _directory = directory ?? (() async => Directory.systemTemp.createTemp('tarteel-audio'));

  static const String recitersEndpoint =
      'https://www.mp3quran.net/api/v3/reciters?language=ar';

  /// خادم احتياطي لو تعذّر جلب فهرس القراء.
  static const String fallbackServer =
      'https://cdn.mp3quran.net/audio/mishary-alafasy/r1/';

  final http.Client _client;
  final Future<Directory> Function() _directory;
  final Map<int, String> _servers = <int, String>{};
  final Set<String> _cancelled = <String>{};

  /// التنزيلات الشغالة: مفتاح المهمة → (الملف، مقبض الكتابة).
  ///
  /// لازمة عشان الإلغاء يقفل المقبض ويمسح الملف فورًا بدل ما يستنى مولّد
  /// المجرى يتفكّ (اللي ممكن يتأخر أو ما يحصلش، فيفضل ملف ناقص على الجهاز).
  final Map<String, _ActiveDownload> _active = <String, _ActiveDownload>{};
  Directory? _root;

  static String _key(int surahId, int reciterId) => '$reciterId:$surahId';

  /// رابط ملف السورة على خادم القارئ.
  static String urlFor(String server, int surahId) {
    final normalized = server.endsWith('/') ? server : '$server/';
    return '$normalized${surahId.toString().padLeft(3, '0')}.mp3';
  }

  /// خادم القارئ من فهرس mp3quran، مع تخزين مؤقت لكل قارئ.
  Future<String> serverFor(int reciterId) async {
    final cached = _servers[reciterId];
    if (cached != null) return cached;
    // قائمة معروفة مقدمًا (قراء أكتر): ما نستناش الفهرس.
    final known = mp3quranServerFor(reciterId);
    if (known != null) {
      _servers[reciterId] = known;
      return known;
    }
    try {
      final response = await _client.get(Uri.parse(recitersEndpoint));
      if (response.statusCode != 200) return fallbackServer;
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final reciters = decoded['reciters'] as List<dynamic>? ?? const [];
      for (final entry in reciters) {
        final reciter = entry as Map<String, dynamic>;
        // معرّفاتنا الإضافية = ١٠٠٠ + معرّف mp3quran.
        final wanted =
            reciterId >= mp3quranIdBase ? reciterId - mp3quranIdBase : reciterId;
        if ((reciter['id'] as num?)?.toInt() != wanted) continue;
        final moshafs = reciter['moshaf'] as List<dynamic>? ?? const [];
        if (moshafs.isEmpty) break;
        final server = (moshafs.first as Map<String, dynamic>)['server'];
        if (server is String && server.isNotEmpty) {
          _servers[reciterId] = server;
          return server;
        }
      }
    } on Exception {
      // فشل الفهرس لا يمنع التنزيل من الخادم الاحتياطي.
    }
    return fallbackServer;
  }

  /// مسار ملف السورة المنزَّل، أو null لو لسه ما نزلش (ت٣).
  @override
  Future<String?> localPathFor({
    required int surahId,
    required int reciterId,
  }) async {
    final file = await fileFor(surahId, reciterId);
    return await file.exists() ? file.path : null;
  }

  /// ملف السورة على الجهاز: `<جذر التخزين>/audio/<قارئ>/<سورة>.mp3`.
  Future<File> fileFor(int surahId, int reciterId) async {
    final root = _root ??= await _directory();
    final dir = Directory('${root.path}/audio/$reciterId');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/${surahId.toString().padLeft(3, '0')}.mp3');
  }

  @override
  Stream<DownloadProgress> start({
    required int surahId,
    required int reciterId,
  }) async* {
    final key = _key(surahId, reciterId);
    _cancelled.remove(key);
    final server = await serverFor(reciterId);
    final url = urlFor(server, surahId);

    final request = http.Request('GET', Uri.parse(url));
    final response = await _client.send(request);
    if (response.statusCode != 200) {
      throw DownloadUnavailable(
        'تعذّر تنزيل السورة من mp3quran (رمز ${response.statusCode}).',
      );
    }
    final total = response.contentLength ?? 0;
    final file = await fileFor(surahId, reciterId);
    final sink = file.openWrite();
    _active[key] = _ActiveDownload(file: file, sink: sink);
    var received = 0;
    var completed = false;
    // try/finally: إلغاء الاشتراك من برّة (إيقاف/إلغاء تنزيل) بيقفل الـsink
    // ويمسح الملف الناقص. قبل كده كان الملف الجزئي بيفضل على الجهاز ومقبض
    // الملف مفتوح، وأي إلغاء كان بيسيب زبالة في مخزن التطبيق.
    try {
      yield DownloadProgress(receivedBytes: 0, totalBytes: total);
      await for (final chunk in response.stream) {
        if (_cancelled.contains(key)) break;
        sink.add(chunk);
        received += chunk.length;
        yield DownloadProgress(receivedBytes: received, totalBytes: total);
      }
      completed = !_cancelled.contains(key);
      if (completed) {
        yield DownloadProgress(
          receivedBytes: received,
          totalBytes: received,
          done: true,
        );
      }
    } finally {
      _active.remove(key);
      try {
        await sink.close();
      } catch (_) {
        // المقبض ممكن يكون اتقفل من الإلغاء.
      }
      if (!completed && await file.exists()) {
        await file.delete();
      }
    }
  }

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {
    final key = _key(surahId, reciterId);
    _cancelled.add(key);
    final active = _active.remove(key);
    if (active == null) return;
    try {
      await active.sink.close();
    } catch (_) {
      // مقبض مقفول بالفعل.
    }
    if (await active.file.exists()) await active.file.delete();
  }
}

/// تنزيل شغّال: الملف ومقبض الكتابة، عشان الإلغاء يقدر يقفل ويمسح.
class _ActiveDownload {
  const _ActiveDownload({required this.file, required this.sink});

  final File file;
  final IOSink sink;
}
