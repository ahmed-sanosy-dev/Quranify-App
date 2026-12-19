import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

/// نقاط نهاية الصوت في مكان واحد.
///
/// السبب (١٩ ديسمبر ٢٠٢٦): كل قياس صوت على المحاكي كان بيفشل لأن المحاكي
/// مالوش شبكة (`Active default network: none`، وكل الدومينات unknown host)،
/// فالصوت بيتثبت عند أول مللي ثانية وكل رقم بعده بيكدب.
///
/// طريقتين للتجاوز، والاتنين مقفولين في الإنتاج:
/// - `--dart-define=TARTEEL_AUDIO_BASE=http://10.0.2.2:8099` — سيرفر محلي.
/// - `--dart-define=TARTEEL_AUDIO_HARNESS=true` — صوت مدمج في التطبيق،
///   بيتنسخ لملفات حقيقية على الجهاز قبل التشغيل. **بيتفعّل في release بس**،
///   فالاختبارات (debug) ما بتتأثرش.
///
/// ليه نسخ لملف مش `asset://`: `just_audio` على أندرويد مابيعرفش scheme
/// اسمه `asset` في `AudioSource.uri` (اتأكدنا من الكود: صفر تعامل مع
/// `asset` في `android/src/main/java`). فأول رن (٥٠٥٢٠٦٩٢٣٦٦) المشغّل علّق
/// على `CONNECTING` والموضع فضل صفر.
class AudioEndpoints {
  /// القيمة اللي بتيجي من البناء. فاضية في الإنتاج.
  static const String builtBase = String.fromEnvironment('TARTEEL_AUDIO_BASE');

  /// وضع الملفات المدمجة. مفعّل من البناء في فرع الهارنس فقط.
  static const bool harnessAssets =
      bool.fromEnvironment('TARTEEL_AUDIO_HARNESS', defaultValue: false);

  /// قيمة خاصة: الصوت من ملفات مدمجة، مش من شبكة.
  static const String assetMode = 'asset';

  /// الملفات المدمجة المتاحة للهارنس (اسم الملف جوّه `assets/audio/harness`).
  static const List<String> harnessFiles = <String>[
    'surah/1.mp3',
    'surah/112.mp3',
    'ayah/1-1.mp3',
    'ayah/1-2.mp3',
    'ayah/1-3.mp3',
  ];

  static String? _debugOverride;
  static String? _materializedBase;

  /// القاعدة الفعلية، أو null لو مفيش تجاوز.
  static String? get override {
    if (_debugOverride != null) return _debugOverride;
    if (builtBase.isNotEmpty) return builtBase;
    if (harnessAssets && kReleaseMode) return assetMode;
    return null;
  }

  static bool get hasOverride => override != null;

  static bool get usesAssets => override == assetMode;

  /// للتست فقط: تفعيل/إلغاء التجاوز.
  @visibleForTesting
  static set debugOverride(String? value) => _debugOverride = value;

  /// للتست فقط: تثبيت القاعدة بعد النسخ.
  @visibleForTesting
  static set debugMaterializedBase(String? value) => _materializedBase = value;

  /// ينسخ الملفات المدمجة لملفات حقيقية ويثبّت قاعدتها.
  ///
  /// بيتنادى مرة واحدة في `main()` قبل `runApp`. في الإنتاج بيرجع فورًا.
  static Future<void> prepareHarnessAssets() async {
    if (!usesAssets) return;
    if (_materializedBase != null) return;
    try {
      final support = await getApplicationSupportDirectory();
      final root = Directory('${support.path}/harness');
      for (final rel in harnessFiles) {
        final target = File('${root.path}/$rel');
        if (await target.exists()) continue;
        await target.parent.create(recursive: true);
        final data = await rootBundle.load('assets/audio/harness/$rel');
        await target.writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
      }
      _materializedBase = 'file://${root.path}';
    } catch (error) {
      debugPrint('harness audio: prepare failed $error');
    }
  }

  static String _base() {
    final value = override ?? '';
    if (value == assetMode) return _materializedBase ?? '';
    return value.replaceAll(RegExp(r'/+$'), '');
  }

  /// اسم الملف الموجود فعلًا: لو السورة مش مدمجة، بنستخدم الأولى عشان
  /// التشغيل يشتغل والقياس يبقى على مسار حقيقي.
  static String _fileFor(String wanted, String fallback) {
    if (_materializedBase == null) return wanted;
    final path = '${_materializedBase!.replaceFirst('file://', '')}/$wanted';
    return File(path).existsSync() ? wanted : fallback;
  }

  /// صوت سورة كاملة.
  static String surahUrl(int surah) =>
      '${_base()}/surah/${_fileFor('$surah.mp3', '1.mp3')}';

  /// صوت آية واحدة.
  static String ayahUrl(int surah, int ayah) =>
      '${_base()}/ayah/${_fileFor('$surah-$ayah.mp3', '1-1.mp3')}';
}
