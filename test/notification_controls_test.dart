import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/audio_handler.dart';
import 'package:quran_fi/services/deferred_audio_handler.dart';

import 'helpers/fake_audio_handler.dart';

/// عيب ع٣ (أحمد، ١.٠.٣): أزرار الإشعار مش بتشتغل.
///
/// سببين اتصلحوا: `AudioService.init` كان ممكن يتنادى أكتر من مرة فتربط
/// أزرار الإشعار بمعالج ميت، وأزرار الإشعار نفسها ما كانش فيها إغلاق ولا
/// ضمان إن مؤشرات الأزرار المضغوطة جوّه المدى.
class _RecordingHandler extends FakeAudioHandler {
  final List<String> calls = <String>[];

  @override
  Future<void> play() async => calls.add('play');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> skipToNext() async => calls.add('next');

  @override
  Future<void> skipToPrevious() async => calls.add('previous');

  @override
  Future<void> seek(Duration position) async => calls.add('seek');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ٢١ ديسمبر ٢٠٢٦ — كان بيعدي وبعدها بيفشل **بعد انتهاء الاختبار**:
  // `initAudioService` بيسيب شغل async شغال (flutter_cache_manager)، والشغل
  // ده بينادي `getTemporaryDirectory` بعد ما الاختبار خلص، فيرمي
  // `MissingPluginException` على التست رَنر. الحل: نجيب مسار مؤقت حقيقي
  // للقناة (الـplugin مش موجود في بيئة الاختبار أصلًا)، ونستنى شوية في
  // tearDown عشان الشغل المعلّق يخلص جوه الاختبار مش بعده.
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => Directory.systemTemp.path,
    );
  });

  tearDown(() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
  });

  group('أزرار الإشعار', () {
    // ١٧ ديسمبر ٢٠٢٦: `stop` اتشال من صف الإشعار. أيقونته مربع مصمت
    // بالتصميم، وكان بيبان كأنه زرار مكسور، وبياكل خانة من العرض المضغوط.
    // ده تغيير في قرار سابق — التست ده كان بيثبّت الأربعة.
    test('وهو شغال: سابق، إيقاف مؤقت، تالي — تلاتة بس', () {
      final controls = notificationControls(true);
      expect(controls.length, 3);
      expect(controls[0], MediaControl.skipToPrevious);
      expect(controls[1], MediaControl.pause);
      expect(controls[2], MediaControl.skipToNext);
      expect(controls.contains(MediaControl.stop), isFalse,
          reason: 'إشعار الميديا في أندرويد تلات كنترولات');
    });

    test('وهو واقف: زر التشغيل بدل الإيقاف', () {
      final controls = notificationControls(false);
      expect(controls[1], MediaControl.play);
      expect(controls.contains(MediaControl.pause), isFalse);
    });

    test('الأزرار المضغوطة جوّه المدى وما بتتكررش', () {
      final controls = notificationControls(true);
      for (final index in kCompactActionIndices) {
        expect(index, lessThan(controls.length),
            reason: 'فهرس مضغوط خارج قائمة الأزرار بيكسر تحديث الإشعار');
      }
      expect(kCompactActionIndices.toSet().length, kCompactActionIndices.length);
    });
  });

  group('المعالج المؤجّل يوصّل أوامر الإشعار', () {
    test('سابق/تالي/انتقال بيوصلوا للمعالج الحقيقي', () async {
      final deferred = DeferredAudioHandler();
      final real = _RecordingHandler();
      deferred.attach(real);

      await deferred.skipToNext();
      await deferred.skipToPrevious();
      await deferred.seek(const Duration(seconds: 30));

      expect(real.calls, <String>['next', 'previous', 'seek']);
    });
  });

  test('تهيئة خدمة الصوت بتتم مرة واحدة مهما اتندت', () async {
    // النداء الأول بيروح للمنصة (مش موجودة في الاختبار) فيفشل، لكن المهم إن
    // النداء التاني بيرجّع نفس المستقبل بدل ما يبني جلسة وسائط تانية.
    final first = initAudioService();
    final second = initAudioService();
    expect(identical(first, second), isTrue);
    await first.then((_) {}, onError: (_) {});
  });
}
