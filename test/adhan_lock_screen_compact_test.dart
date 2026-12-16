// شاشة القفل: الإشعار المطوي لازم يعرض الكارت المضغوط بأزراره، مش صف النظام.
//
// عيب مقاس ١٦ ديسمبر: lockscreen_card=1 · lockscreen_stop_btn=0 ·
// lockscreen_mute_btn=0 — الكارت الكبير أطول من الارتفاع المطوي فالنظام رجع
// لقالبه العادي، والمستخدم كان لازم يفتح الإشعار عشان يوقّف الأذان.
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

  test('فيه إيقاف وكتم، وكل واحد له PendingIntent', () {
    expect(layout, contains('@+id/adhan_compact_stop'));
    expect(layout, contains('@+id/adhan_compact_mute'));
    expect(service,
        contains('setOnClickPendingIntent(R.id.adhan_compact_stop, stop)'));
    expect(
        service,
        contains(
            'setOnClickPendingIntent(R.id.adhan_compact_mute, muteIntent)'));
  });

  test('المطوي = المضغوط، والمفصّل = الكارت الكامل', () {
    expect(service, contains('.setCustomContentView(compact)'));
    expect(service, contains('.setCustomBigContentView(card)'));
  });

  test('الكارت الكامل زي ما هو: التلات أزرار والعدّاد', () {
    final full = _read('android/app/src/main/res/layout/adhan_card.xml');
    for (final id in <String>[
      'adhan_card_stop',
      'adhan_card_mute',
      'adhan_card_open',
      'adhan_card_remaining',
    ]) {
      expect(full, contains('@+id/$id'), reason: id);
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
