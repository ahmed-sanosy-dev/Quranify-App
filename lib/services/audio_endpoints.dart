import 'package:flutter/foundation.dart';

/// نقاط نهاية الصوت في مكان واحد.
///
/// السبب (١٩ ديسمبر ٢٠٢٦): كل قياس صوت على المحاكي كان بيفشل لأن المحاكي
/// مالوش شبكة (`Active default network: none`، وكل الدومينات unknown host)،
/// فالصوت بيتثبت عند أول مللي ثانية وكل رقم بعده بيكدب.
///
/// طريقتين للتجاوز، والاتنين مقفولين في الإنتاج:
/// - `--dart-define=TARTEEL_AUDIO_BASE=http://10.0.2.2:8099` — سيرفر محلي.
/// - `--dart-define=TARTEEL_AUDIO_HARNESS=true` — صوت مدمج في التطبيق
///   (`assets/audio/harness/...`). ده أضمن لأن المحاكي ممكن يبقى بلا شبكة
///   خالص. **بيتفعّل في release بس**، فالاختبارات (debug) ما بتتأثرش.
class AudioEndpoints {
  /// القيمة اللي بتيجي من البناء. فاضية في الإنتاج.
  static const String builtBase = String.fromEnvironment('TARTEEL_AUDIO_BASE');

  /// وضع الملفات المدمجة. مفعّل من البناء في فرع الهارنس فقط.
  static const bool harnessAssets =
      bool.fromEnvironment('TARTEEL_AUDIO_HARNESS', defaultValue: false);

  /// قيمة خاصة: الصوت من ملفات مدمجة، مش من شبكة.
  static const String assetMode = 'asset';

  static String? _debugOverride;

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

  static String _base() {
    final value = override ?? '';
    if (value == assetMode) return 'asset:///assets/audio/harness';
    return value.replaceAll(RegExp(r'/+$'), '');
  }

  /// صوت سورة كاملة.
  static String surahUrl(int surah) => '${_base()}/surah/$surah.mp3';

  /// صوت آية واحدة.
  static String ayahUrl(int surah, int ayah) => '${_base()}/ayah/$surah-$ayah.mp3';
}
