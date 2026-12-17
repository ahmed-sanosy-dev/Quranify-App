// أزرار «السابق/التالي» في الإشعار (أحمد، ١٢ ديسمبر ٢٠٢٦): «ليه مقدرش أتحكم
// في المشغل من الإشعارات».
//
// حاجتين اتقاسوا على الجهاز:
// - الجلسة بتعلن SKIP_TO_NEXT والطابور فيه سورة واحدة، فالزر بيبان ومش بيعمل
//   حاجة.
// - «التالي» والخلط شغّال كان بيروح لسورة غلط: `queue` في ترتيب التشغيل،
//   و`seek(index:)` بياخد فهرس في الترتيب الأصلي.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/audio_handler.dart';
import 'package:quran_fi/services/deferred_audio_handler.dart';

import 'helpers/fake_audio_handler.dart';

/// معالج بيسجّل أوامر الشريط.
class _RecordingHandler extends FakeAudioHandler {
  final List<String> calls = <String>[];

  @override
  Future<void> fastForward() async => calls.add('fastForward');

  @override
  Future<void> rewind() async => calls.add('rewind');
}

void main() {
  group('الخلط: مكان التشغيل → الفهرس الأصلي', () {
    // ترتيب التشغيل بعد الخلط: الأصلي ١، ٢، ٠.
    const shuffleIndices = <int>[1, 2, 0];

    test('مكان ٢ في ترتيب التشغيل = الأصل ٠', () {
      expect(
        originalIndexFor(
          playIndex: 2,
          shuffleModeEnabled: true,
          shuffleIndices: shuffleIndices,
        ),
        0,
      );
      expect(
        originalIndexFor(
          playIndex: 1,
          shuffleModeEnabled: true,
          shuffleIndices: shuffleIndices,
        ),
        2,
      );
    });

    test('من غير خلط المكان هو الفهرس', () {
      expect(
        originalIndexFor(
          playIndex: 2,
          shuffleModeEnabled: false,
          shuffleIndices: shuffleIndices,
        ),
        2,
      );
    });

    test('بره المدى بيرجع null مش استثناء', () {
      expect(
        originalIndexFor(
          playIndex: 5,
          shuffleModeEnabled: true,
          shuffleIndices: shuffleIndices,
        ),
        isNull,
      );
      expect(
        originalIndexFor(
          playIndex: null,
          shuffleModeEnabled: false,
          shuffleIndices: shuffleIndices,
        ),
        isNull,
      );
    });
  });

  group('هدف «التالي»/«السابق»: مصدر حقيقة واحد', () {
    MediaItem item(int id) =>
        MediaItem(id: id.toString().padLeft(3, '0'), title: 'سورة $id');

    test('طابور فيه سورة واحدة ومش آخر سورة: الهدف السورة اللي بعدها', () {
      final target = skipTargetFor(
          queue: <MediaItem>[item(1)], playIndex: 0, forward: true);
      expect(target, isNotNull, reason: 'الزر لازم يظهر ووراه حاجة فعلًا');
      expect(target!.surahId, 2);
      expect(target.playIndex, isNull);
    });

    test('آخر سورة (١١٤): مفيش تالي', () {
      expect(
        skipTargetFor(
            queue: <MediaItem>[item(114)], playIndex: 0, forward: true),
        isNull,
      );
    });

    test('أول سورة: مفيش سابق', () {
      expect(
        skipTargetFor(
            queue: <MediaItem>[item(1)], playIndex: 0, forward: false),
        isNull,
      );
    });

    test('فيه عنصر بعده في الطابور: الهدف من الطابور', () {
      final target = skipTargetFor(
        queue: <MediaItem>[item(1), item(5)],
        playIndex: 0,
        forward: true,
      );
      expect(target!.playIndex, 1);
      expect(target.surahId, isNull);
    });

    test('الزر بيظهر من نفس الدالة اللي بتنفّذ', () {
      final hasNext = skipTargetFor(
              queue: <MediaItem>[item(1)], playIndex: 0, forward: true) !=
          null;
      final controls = notificationControls(
        false,
        hasNext: hasNext,
        hasPrevious: false,
      );
      expect(controls.contains(MediaControl.skipToNext), isTrue);
      expect(controls.contains(MediaControl.skipToPrevious), isFalse);
    });
  });

  // الجلسة بتعلن REWIND/FAST_FORWARD دايمًا (AUTO_ENABLED_ACTIONS)، فلازم
  // الأوامر توصل للمعالج فعلًا مش تروح لافتراضي ما بيعملش حاجة.
  test('تقديم/إرجاع الشريط بيوصلوا للمعالج الحقيقي', () async {
    final deferred = DeferredAudioHandler();
    final real = _RecordingHandler();
    deferred.attach(real);

    await deferred.fastForward();
    await deferred.rewind();

    expect(real.calls, <String>['fastForward', 'rewind']);
  });

  group('أزرار الإشعار ما تكذبش', () {
    test('طابور فيه سورة واحدة: مفيش «تالي» ولا «سابق»', () {
      final controls = notificationControls(
        false,
        hasNext: false,
        hasPrevious: false,
      );
      expect(controls.contains(MediaControl.skipToNext), isFalse);
      expect(controls.contains(MediaControl.skipToPrevious), isFalse);
      expect(controls.first, MediaControl.play);
      // ١٧ ديسمبر ٢٠٢٦: بقى كنترول واحد (تشغيل/إيقاف مؤقت) بعد شيل `stop`.
      expect(controls.length, 1);
      // المؤشرات المضغوطة جوّه المدى، وإلا تحديث الإشعار بيفشل.
      for (final index in compactActionIndicesFor(controls.length)) {
        expect(index, lessThan(controls.length));
      }
      expect(compactActionIndicesFor(controls.length), <int>[0]);
    });

    test('فيه سابق بس', () {
      final controls = notificationControls(
        true,
        hasNext: false,
        hasPrevious: true,
      );
      expect(controls.first, MediaControl.skipToPrevious);
      expect(controls.contains(MediaControl.skipToNext), isFalse);
      expect(controls.contains(MediaControl.pause), isTrue);
      expect(compactActionIndicesFor(controls.length), <int>[0, 1]);
    });

    // ١٧ ديسمبر ٢٠٢٦: `stop` اتشال من صف الإشعار — تلاتة بس.
    test('الاتنين موجودين: سابق، إيقاف مؤقت، تالي', () {
      final controls = notificationControls(true);
      expect(controls, <MediaControl>[
        MediaControl.skipToPrevious,
        MediaControl.pause,
        MediaControl.skipToNext,
      ]);
      expect(compactActionIndicesFor(controls.length), <int>[0, 1, 2]);
    });
  });
}
