// الخلط العشوائي بيكسر المدة (أحمد، ١٢ ديسمبر ٢٠٢٦): «سورة البقرة شغالة، دست
// على خلط عشوائي، لقيت المشغل شغال لكن السورة بتظهر والخط بـ00:00–00:00».
//
// الحقيتان من just_audio ٠.١٠.٤:
// - `queue` مبني من `effectiveSequence` = ترتيب التشغيل المخلوط (سطر ٢١٧٢).
// - `currentIndex` فهرس في الترتيب الأصلي (سطر ٥٥٠).
// فقراءة `queue[currentIndex]` بعد الخلط بتختار سورة تانية، ومدتها null.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/audio_handler.dart';

MediaItem _item(String id) => MediaItem(id: id, title: id);

void main() {
  // ترتيب التشغيل بعد الخلط: العنصر الأصلي ١، ثم ٢، ثم ٠.
  final queue = <MediaItem>[
    _item('original1'),
    _item('original2'),
    _item('original0'),
  ];
  const shuffleIndices = <int>[1, 2, 0];

  test('بعد الخلط: العنصر الشغّال هو اللي في مكانه بترتيب التشغيل', () {
    // الأصل ٢ شغّال، ومكانه في ترتيب التشغيل ١.
    final index = playIndexFor(
      currentIndex: 2,
      queueLength: queue.length,
      shuffleModeEnabled: true,
      shuffleIndices: shuffleIndices,
    );
    expect(index, 1);
    expect(mediaItemAt(queue, index)!.id, 'original2');
    // القراءة الساذجة (الفهرس زي ما هو) بتختار سورة تانية.
    expect(mediaItemAt(queue, 2)!.id, 'original0');
  });

  test('من غير خلط: الفهرس زي ما هو', () {
    expect(
      playIndexFor(
        currentIndex: 2,
        queueLength: queue.length,
        shuffleModeEnabled: false,
        shuffleIndices: shuffleIndices,
      ),
      2,
    );
  });

  test('فهرس بره المدى بيرجع null مش استثناء جوّه المستمع', () {
    // مكان العنصر في ترتيب التشغيل بره طول القائمة.
    expect(
      playIndexFor(
        currentIndex: 2,
        queueLength: 1,
        shuffleModeEnabled: true,
        shuffleIndices: shuffleIndices,
      ),
      isNull,
    );
    // الأصل ٠ مش موجود في shuffleIndices ⇒ -1، وده كان بيرمي RangeError.
    expect(
      playIndexFor(
        currentIndex: 0,
        queueLength: 3,
        shuffleModeEnabled: true,
        shuffleIndices: const <int>[1, 2],
      ),
      isNull,
    );
    expect(
      playIndexFor(
        currentIndex: null,
        queueLength: 3,
        shuffleModeEnabled: false,
        shuffleIndices: shuffleIndices,
      ),
      isNull,
    );
  });
}
