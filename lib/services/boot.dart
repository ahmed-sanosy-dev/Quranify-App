import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:quran_fi/services/audio_handler.dart';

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
