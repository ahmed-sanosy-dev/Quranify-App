import 'package:audio_service/audio_service.dart';
import 'package:audio_service_platform_interface/audio_service_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/audio_handler.dart';

/// معالج ساكن: بياخد `BaseAudioHandler` زي ما هو (مفيش قائمة ولا تشغيل)،
/// فمفيش مشغّل حقيقي ولا منصة صوت في الاختبار.
class _SilentHandler extends BaseAudioHandler {}

/// عيب (أحمد، ١٢ ديسمبر ٢٠٢٦): «مقدرش أتحكم في المشغل من الإشعارات تشغيل
/// إيقاف تبديل».
///
/// الأزرار كانت مسجّلة فعلًا (`notificationControls` و`kCompactActionIndices`)،
/// فالعيب في الإعداد اللي بيتبعت لأندرويد: الخدمة كانت بتخرج من الحالة
/// الأمامية أول ما التلاوة تقف، وأندرويد بيقدر يقتلها والإشعار يختفي بأزراره.
///
/// الاختبار بيقرا الإعداد من آخر نقطة في السلسلة، `AudioServicePlatform
/// .configure`، وهي اللي بتوصل لخدمة أندرويد فعلًا.
class _CapturingPlatform extends AudioServicePlatform {
  ConfigureRequest? configured;
  int configureCount = 0;

  @override
  Future<void> configure(ConfigureRequest request) async {
    configureCount++;
    configured = request;
  }

  @override
  void setHandlerCallbacks(AudioHandlerCallbacks callbacks) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // `AudioService.init` بيبني `DefaultCacheManager` (لكاش صور الأغلفة)، وده
  // بيسأل path_provider عن مجلد التخزين. في الاختبار مفيش إضافة مسجّلة،
  // فبنرد عليه بمجلد مؤقت بدل ما يرمي MissingPluginException.
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => '/tmp/tarteel-audio-service-test',
    );
  });

  test('الإعداد اللي بيوصل للخدمة: تفضل في المقدمة وقت الإيقاف', () async {
    final platform = _CapturingPlatform();
    AudioServicePlatform.instance = platform;

    final handler = await initAudioService(builder: () => _SilentHandler());
    expect(handler, isA<_SilentHandler>());
    expect(platform.configureCount, 1,
        reason: 'الإعداد لازم يوصل للخدمة مرة واحدة بالظبط');

    final config = platform.configured!.config;
    expect(config.androidStopForegroundOnPause, isFalse,
        reason: 'مع true الخدمة بتنزل لأولوية واطية وقت الإيقاف، وأندرويد حرّ '
            'يقتلها، فالإشعار يختفي ومفيش أزرار تتحكم في حاجة');
    expect(config.androidNotificationOngoing, isFalse);
    // ١٧ ديسمبر ٢٠٢٦: معرّف القناة بقى باسم التطبيق مش اسم مشروع تاني.
    expect(config.androidNotificationChannelId, 'com.tarteel.app.audio');
    expect(config.androidNotificationIcon, 'drawable/$kNotificationIconName');
  });

  test('الأزرار اللي أحمد طلبها موجودة في الحالة الواقفة كمان', () {
    final paused = notificationControls(false);
    expect(paused.contains(MediaControl.play), isTrue);
    expect(paused.contains(MediaControl.skipToNext), isTrue);
    expect(paused.contains(MediaControl.skipToPrevious), isTrue);
    expect(kCompactActionIndices.every((i) => i < paused.length), isTrue,
        reason: 'فهرس مضغوط خارج المدى بيكسر تحديث الإشعار');
  });
}
