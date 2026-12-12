// ربط إعداد السرعة بالمشغّل: القيمة المحفوظة بتتطبق عند فتح التطبيق، وأي
// تغيير من الواجهة بيوصل للمشغّل على طول، والإيقاف بيرجّعه لسرعة طبيعية.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/playback_speed.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingSink implements RecitationSpeedSink {
  final List<double> speeds = <double>[];

  @override
  Future<void> setSpeed(double speed) async => speeds.add(speed);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('السرعة المحفوظة بتتطبق على المشغّل عند الفتح', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'playbackSpeedEnabled': true,
      'playbackSpeedValue': 1.25,
    });
    final settings = PlaybackSpeedSettings();
    final sink = _RecordingSink();

    final binding = await initPlaybackSpeed(settings: settings, sink: sink);

    expect(sink.speeds, <double>[1.25],
        reason: 'المستخدم اختار ١٫٢٥× قبل كده، ولازم يسمعها من أول تشغيل');
    binding.dispose();
  });

  test('اختيار سرعة من الواجهة بيوصل للمشغّل على طول', () async {
    final settings = PlaybackSpeedSettings();
    final sink = _RecordingSink();
    final binding = await initPlaybackSpeed(settings: settings, sink: sink);

    await settings.choose(PlaybackSpeed.x075);
    await Future<void>.delayed(Duration.zero);

    expect(sink.speeds, <double>[1, 0.75]);
    binding.dispose();
  });

  test('إيقاف السرعة بيرجّع المشغّل لسرعة طبيعية', () async {
    final settings = PlaybackSpeedSettings();
    final sink = _RecordingSink();
    final binding = await initPlaybackSpeed(settings: settings, sink: sink);

    await settings.choose(PlaybackSpeed.x15);
    await settings.setEnabled(false);
    await Future<void>.delayed(Duration.zero);

    expect(sink.speeds, <double>[1, 1.5, 1]);
    binding.dispose();
  });

  test('من غير مشغّل (الويب) الربط ما بيكسرش حاجة', () async {
    final settings = PlaybackSpeedSettings();

    final binding = await initPlaybackSpeed(settings: settings, sink: null);

    expect(settings.appliedSpeed, 1);
    binding.dispose();
  });
}
