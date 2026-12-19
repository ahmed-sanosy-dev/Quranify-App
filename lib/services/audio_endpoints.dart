import 'package:flutter/foundation.dart';

/// نقاط نهاية الصوت في مكان واحد.
///
/// السبب (١٩ ديسمبر ٢٠٢٦): كل قياس صوت على المحاكي كان بيفشل لأن المحاكي
/// مالوش شبكة (`Active default network: none`، وكل الدومينات unknown host)،
/// فالصوت بيتثبت عند أول مللي ثانية وكل رقم بعده بيكدب. الحل إن الهارنس
/// يشغّل سيرفر محلي على `10.0.2.2` والتطبيق يقرأ منه.
///
/// التجاوز بيتفعّل بـ`--dart-define=TARTEEL_AUDIO_BASE=http://10.0.2.2:8099`
/// وقت البناء، أو من التست بـ[debugOverride]. في الإنتاج القيمة فاضية،
/// فكل المسارات بترجع لسلوكها الأصلي بالحرف.
class AudioEndpoints {
  /// القيمة اللي بتيجي من البناء. فاضية في الإنتاج.
  static const String builtBase = String.fromEnvironment('TARTEEL_AUDIO_BASE');

  static String? _debugOverride;

  /// القاعدة الفعلية، أو null لو مفيش تجاوز.
  static String? get override {
    final value = _debugOverride ?? builtBase;
    return value.isEmpty ? null : value;
  }

  static bool get hasOverride => override != null;

  /// للتست فقط: تفعيل/إلغاء التجاوز.
  @visibleForTesting
  static set debugOverride(String? value) => _debugOverride = value;

  /// قيمة خاصة للهارنس: الصوت بيتقرا من ملفات مدمجة في التطبيق، مش من شبكة
  /// ولا سيرفر. المحاكي ممكن يبقى بلا شبكة خالص، والملف المدمج أضمن من أي
  /// سيرفر على `10.0.2.2`.
  static const String assetMode = 'asset';

  static bool get usesAssets => override == assetMode;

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
