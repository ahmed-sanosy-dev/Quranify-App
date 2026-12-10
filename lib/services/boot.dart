import 'dart:async';
import 'dart:developer' as developer;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:quran_fi/services/audio_handler.dart';
import 'package:quran_fi/services/deferred_audio_handler.dart';

/// تهيئة خدمة الصوت بحيث لا تمنع فتح التطبيق أبدًا.
///
/// العيب اللي اتصلح هنا (١٠ ديسمبر ٢٠٢٦): `main()` كان بيعمل
/// `await AudioService.init()` قبل `runApp` بلا مهلة وبلا التقاط خطأ. أي تعليق
/// أو استثناء في تهيئة الخدمة — وأشهرها بعد إيقاف التطبيق إجباريًا وهو يشغّل
/// تلاوة، فالخدمة الأمامية كانت مقتولة وطلب إعادة تشغيلها قد يُرفض أو يتعلّق —
/// معناه إن `runApp` ما بيتنفذش خالص: شاشة متجمدة بلا واجهة وبلا رسالة.
///
/// الحل: مهلة محددة، والتقاط أي خطأ، والرجوع إلى معالج صامت (`BaseAudioHandler`)
/// فالتطبيق يفتح ويتصفح ويقرأ، والاستماع وحده ينزل مستوى لو الخدمة فشلت.
Future<AudioHandler> safeInitAudioService({
  Duration timeout = const Duration(seconds: 8),
  Future<AudioHandler> Function() init = initAudioService,
}) async {
  try {
    return await init().timeout(timeout);
  } catch (_) {
    return BaseAudioHandler();
  }
}

/// يهيّئ خدمة الصوت في الخلفية بعد ما الواجهة تظهر، ويسجّل الوقت والسبب.
///
/// عيب «تجمد المشغل» (١٠ ديسمبر ٢٠٢٦): المهلة وحدها ما كانتش كفاية، لأن
/// الانتظار نفسه (٨ ثواني) كان قبل أول إطار. هنا مفيش انتظار في مسار الفتح:
/// `runApp` بيتنفذ الأول، والتهيئة تحصل بعد أول إطار.
Future<AudioHandler?> bootAudioInBackground(
  DeferredAudioHandler deferred, {
  Duration timeout = const Duration(seconds: 8),
  Future<AudioHandler> Function() init = initAudioService,
}) async {
  final watch = Stopwatch()..start();
  developer.log('audio boot: start', name: 'tarteel.audio');

  Future<AudioHandler> start() async {
    final handler = await safeInitAudioService(timeout: timeout, init: init);
    if (handler is BaseAudioHandler && handler.runtimeType == BaseAudioHandler) {
      throw StateError('audio service init failed or timed out');
    }
    return handler;
  }

  // أول ما أي نداء يطلب المعالج، يبدأ/يعيد التهيئة بنفس الدالة.
  deferred.ensureReady = start;

  try {
    final handler = await start();
    deferred.attach(handler);
    developer.log(
        'audio boot: ready in ${watch.elapsedMilliseconds}ms', name: 'tarteel.audio');
    return handler;
  } catch (error, stack) {
    developer.log('audio boot: failed after ${watch.elapsedMilliseconds}ms: $error',
        name: 'tarteel.audio', error: error, stackTrace: stack);
    deferred.initError.value = error;
    return null;
  }
}
