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
      // المؤشرات المضغوطة جوّه المدى، وإلا تحديث الإشعار بيفشل.
      for (final index in compactActionIndicesFor(controls.length)) {
        expect(index, lessThan(controls.length));
      }
      expect(compactActionIndicesFor(controls.length), <int>[0, 1]);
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
      expect(compactActionIndicesFor(controls.length), <int>[0, 1, 2]);
    });

    test('الاتنين موجودين: زي الأصل', () {
      final controls = notificationControls(true);
      expect(controls, <MediaControl>[
        MediaControl.skipToPrevious,
        MediaControl.pause,
        MediaControl.skipToNext,
        MediaControl.stop,
      ]);
      expect(compactActionIndicesFor(controls.length), <int>[0, 1, 2]);
    });
  });
}
