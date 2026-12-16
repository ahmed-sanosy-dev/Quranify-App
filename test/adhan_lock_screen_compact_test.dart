// شاشة القفل: الكارت المضغوط للقراءة، والتحكم من أفعال الإشعار.
//
// تاريخ: ١٦ ديسمبر كان الكارت فيه أزرار RemoteViews، وشاشة القفل مابترسمش
// أزرار RemoteViews — صفر عُقد «إيقاف»/«كتم» والصوت شغال. الاتجاه الجديد:
// مجموعة تحكم واحدة (addAction) والكارت بيقرا بس.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  final layout =
      _read('android/app/src/main/res/layout/adhan_card_compact.xml');
  final service = _read(
      'android/app/src/main/kotlin/com/tarteel/app/AdhanPlaybackService.kt');

  test('الكارت المضغوط صف واحد بارتفاع ٦٤dp', () {
    // الجذر هو اللي ٦٤dp (أقصى ارتفاع مطوي مقبول)؛ العناصر الداخلية
    // بتفضل wrap_content عشان تاخد ارتفاع سطرها بس.
    final rootStart = layout.indexOf('adhan_compact_root');
    final rootTag = layout.substring(rootStart, layout.indexOf('>', rootStart));
    expect(rootTag, contains('android:layout_height="64dp"'));
    expect(rootTag, contains('android:orientation="horizontal"'),
        reason: 'صف واحد: النص على جنب والأزرار على الجنب التاني');
  });

  test('مفيش أزرار في الكارت المضغوط — التحكم من أفعال الإشعار', () {
    expect(layout, isNot(contains('adhan_compact_stop')));
    expect(layout, isNot(contains('adhan_compact_mute')));
    // الفعلين على الـbuilder، وهي اللي شاشة القفل بترسمها.
    expect(service, contains('.addAction('));
    expect(service, contains('"إيقاف الأذان"'));
  });

  test('المطوي = المضغوط، والمفصّل = الكارت الكامل', () {
    expect(service, contains('.setCustomContentView(compact)'));
    expect(service, contains('.setCustomBigContentView(card)'));
  });

  test('الكارت الكامل: العدّاد بس، ومفيش أزرار جوّاه', () {
    final full = _read('android/app/src/main/res/layout/adhan_card.xml');
    expect(full, contains('@+id/adhan_card_remaining'));
    expect(full, contains('@+id/adhan_card_title'));
    for (final id in <String>[
      'adhan_card_stop',
      'adhan_card_mute',
      'adhan_card_open',
    ]) {
      expect(full, isNot(contains('@+id/$id')), reason: id);
    }
  });

  test('عناصر RemoteViews المسموحة بس: مفيش Space ولا ConstraintLayout', () {
    for (final banned in <String>[
      'android.widget.Space',
      'Space',
      'ConstraintLayout'
    ]) {
      expect(layout, isNot(contains(banned)), reason: banned);
    }
  });
}
